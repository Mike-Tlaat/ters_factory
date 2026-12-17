import '../database/app_database.dart';

/// Summary of imported rows and warnings returned by [SqlDumpImporter].
class SqlImportReport {
  const SqlImportReport({
    required this.tableRowCounts,
    required this.skippedStatements,
    required this.warnings,
  });

  final Map<String, int> tableRowCounts;
  final int skippedStatements;
  final List<String> warnings;

  int get totalImportedRows => tableRowCounts.values.fold<int>(0, (sum, count) => sum + count);
}

/// Parses MySQL phpMyAdmin / `mysqldump` `.sql` dumps and imports data into local SQLite.
class SqlDumpImporter {
  const SqlDumpImporter._();

  static const Set<String> _ignoredTables = <String>{
    'calendar',
    'supplier_cash_advances', // MySQL DB view; app queries `supplier_child_advances` directly.
  };

  /// Imports all supported `INSERT [IGNORE] INTO ... VALUES ...` statements inside a transaction.
  ///
  /// When [replaceExistingData] is true, existing rows in imported tables are cleared first
  /// so primary keys and foreign keys match the MySQL backup snapshot cleanly.
  static Future<SqlImportReport> importMySqlDump({
    required AppDatabase db,
    required String sqlContent,
    bool replaceExistingData = true,
  }) async {
    final statements = _splitStatements(sqlContent);
    final parsedInserts = <_ParsedInsert>[];
    final warnings = <String>[];
    int skipped = 0;

    for (final stmt in statements) {
      final trimmed = stmt.trim();
      if (trimmed.isEmpty) continue;
      if (!trimmed.toUpperCase().startsWith('INSERT')) {
        skipped++;
        continue;
      }
      final parsed = _parseInsertStatement(trimmed);
      if (parsed == null) {
        warnings.add(
          'تعذر تحليل جملة INSERT: ${trimmed.substring(0, trimmed.length.clamp(0, 70))}...',
        );
        skipped++;
        continue;
      }
      if (_ignoredTables.contains(parsed.tableName)) {
        continue;
      }
      parsedInserts.add(parsed);
    }

    // Read actual SQLite columns per table so extra/missing columns never crash import.
    final Map<String, Set<String>> schemaColumns = <String, Set<String>>{};
    final tableRows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",
        )
        .get();
    for (final row in tableRows) {
      final tableName = row.read<String>('name');
      final info = await db.customSelect('PRAGMA table_info("$tableName");').get();
      schemaColumns[tableName] = info.map((c) => c.read<String>('name')).toSet();
    }

    final counts = <String, int>{};
    await db.customStatement('PRAGMA foreign_keys = OFF;');
    try {
      await db.transaction(() async {
        if (replaceExistingData) {
          final targetTables = parsedInserts.map((p) => p.tableName).toSet();
          for (final t in targetTables) {
            if (schemaColumns.containsKey(t)) {
              await db.customStatement('DELETE FROM "$t";');
            }
          }
        }

        for (final ins in parsedInserts) {
          final validCols = schemaColumns[ins.tableName];
          if (validCols == null) {
            warnings.add('تم تجاهل جدول غير معروف: ${ins.tableName}');
            continue;
          }

          final cols = ins.columns;
          final keptIndices = <int>[];
          final keptColNames = <String>[];
          if (cols != null) {
            for (int i = 0; i < cols.length; i++) {
              if (validCols.contains(cols[i])) {
                keptIndices.add(i);
                keptColNames.add(cols[i]);
              }
            }
          }

          for (final tuple in ins.rows) {
            if (cols != null && keptColNames.isNotEmpty && tuple.length >= keptIndices.length) {
              final placeholders = List.filled(keptColNames.length, '?').join(', ');
              final colListSql = keptColNames.map((c) => '"$c"').join(', ');
              final args = keptIndices.map((idx) => _toVariable(tuple[idx])).toList();
              await db.customStatement(
                'INSERT OR REPLACE INTO "${ins.tableName}" ($colListSql) VALUES ($placeholders);',
                args,
              );
              counts[ins.tableName] = (counts[ins.tableName] ?? 0) + 1;
            } else if (cols == null) {
              final placeholders = List.filled(tuple.length, '?').join(', ');
              final args = tuple.map(_toVariable).toList();
              await db.customStatement(
                'INSERT OR REPLACE INTO "${ins.tableName}" VALUES ($placeholders);',
                args,
              );
              counts[ins.tableName] = (counts[ins.tableName] ?? 0) + 1;
            }
          }
        }
      });

      await db.ensureDefaultSeedData();
    } finally {
      await db.customStatement('PRAGMA foreign_keys = ON;');
    }

    return SqlImportReport(
      tableRowCounts: counts,
      skippedStatements: skipped,
      warnings: warnings,
    );
  }

  static Object? _toVariable(Object? value) {
    if (value == null) return null;
    if (value is num || value is String) return value;
    return value.toString();
  }

  /// Splits SQL text into top-level semicolon-terminated statements respecting strings & comments.
  static List<String> _splitStatements(String sql) {
    final result = <String>[];
    final buf = StringBuffer();
    bool inSingle = false;
    bool inDouble = false;
    bool inLineComment = false;
    bool inBlockComment = false;

    for (int i = 0; i < sql.length; i++) {
      final c = sql[i];
      final next = i + 1 < sql.length ? sql[i + 1] : '';

      if (inLineComment) {
        if (c == '\n') inLineComment = false;
        continue;
      }
      if (inBlockComment) {
        if (c == '*' && next == '/') {
          inBlockComment = false;
          i++;
        }
        continue;
      }

      if (!inSingle && !inDouble) {
        if (c == '-' && next == '-') {
          inLineComment = true;
          i++;
          continue;
        }
        if (c == '#') {
          inLineComment = true;
          continue;
        }
        if (c == '/' && next == '*') {
          inBlockComment = true;
          i++;
          continue;
        }
      }

      if (c == r'\' && (inSingle || inDouble)) {
        buf.write(c);
        if (i + 1 < sql.length) {
          buf.write(sql[++i]);
        }
        continue;
      }

      if (c == "'" && !inDouble) {
        if (inSingle && next == "'") {
          buf.write("''");
          i++;
          continue;
        }
        inSingle = !inSingle;
        buf.write(c);
        continue;
      }

      if (c == '"' && !inSingle) {
        inDouble = !inDouble;
        buf.write(c);
        continue;
      }

      if (c == ';' && !inSingle && !inDouble) {
        final s = buf.toString().trim();
        if (s.isNotEmpty) result.add(s);
        buf.clear();
        continue;
      }

      buf.write(c);
    }

    final tail = buf.toString().trim();
    if (tail.isNotEmpty) result.add(tail);
    return result;
  }

  static _ParsedInsert? _parseInsertStatement(String stmt) {
    final headerMatch = RegExp(
      r'^INSERT\s+(?:IGNORE\s+)?INTO\s+[`"]?([A-Za-z0-9_]+)[`"]?\s*',
      caseSensitive: false,
    ).firstMatch(stmt);
    if (headerMatch == null) return null;

    final tableName = headerMatch.group(1)!;
    int pos = headerMatch.end;

    // Optional column list (...)
    List<String>? columns;
    if (pos < stmt.length && stmt[pos] == '(') {
      final closeIdx = _findClosingParen(stmt, pos);
      if (closeIdx < 0) return null;
      final colSection = stmt.substring(pos + 1, closeIdx);
      columns = colSection
          .split(',')
          .map((c) => c.trim().replaceAll('`', '').replaceAll('"', ''))
          .where((c) => c.isNotEmpty)
          .toList();
      pos = closeIdx + 1;
    }

    final valuesMatch = RegExp(
      r'^\s*VALUES\s*',
      caseSensitive: false,
    ).firstMatch(stmt.substring(pos));
    if (valuesMatch == null) return null;
    pos += valuesMatch.end;

    final rows = _parseValueTuples(stmt.substring(pos));
    return _ParsedInsert(tableName: tableName, columns: columns, rows: rows);
  }

  static int _findClosingParen(String s, int openIdx) {
    bool inQuote = false;
    String quoteChar = '';
    for (int i = openIdx + 1; i < s.length; i++) {
      final c = s[i];
      if (inQuote) {
        if (c == r'\') {
          i++;
        } else if (c == quoteChar) {
          inQuote = false;
        }
      } else {
        if (c == "'" || c == '"') {
          inQuote = true;
          quoteChar = c;
        } else if (c == ')') {
          return i;
        }
      }
    }
    return -1;
  }

  static List<List<Object?>> _parseValueTuples(String raw) {
    final rows = <List<Object?>>[];
    int i = 0;
    while (i < raw.length) {
      while (i < raw.length &&
          (raw[i] == ' ' || raw[i] == '\n' || raw[i] == '\r' || raw[i] == '\t' || raw[i] == ',')) {
        i++;
      }
      if (i >= raw.length || raw[i] != '(') break;
      i++; // skip '('
      final tuple = <Object?>[];
      while (i < raw.length) {
        while (i < raw.length &&
            (raw[i] == ' ' || raw[i] == '\n' || raw[i] == '\r' || raw[i] == '\t')) {
          i++;
        }
        if (i >= raw.length) break;
        if (raw[i] == ')') {
          i++;
          break;
        }

        if (raw[i] == "'" || raw[i] == '"') {
          final quote = raw[i++];
          final sb = StringBuffer();
          while (i < raw.length) {
            final c = raw[i];
            if (c == r'\' && i + 1 < raw.length) {
              final esc = raw[++i];
              switch (esc) {
                case 'n':
                  sb.write('\n');
                case 'r':
                  sb.write('\r');
                case 't':
                  sb.write('\t');
                case '0':
                  sb.write('\u0000');
                default:
                  sb.write(esc);
              }
              i++;
              continue;
            }
            if (c == quote) {
              if (i + 1 < raw.length && raw[i + 1] == quote) {
                sb.write(quote);
                i += 2;
                continue;
              }
              i++;
              break;
            }
            sb.write(c);
            i++;
          }
          tuple.add(sb.toString());
        } else {
          final start = i;
          while (i < raw.length && raw[i] != ',' && raw[i] != ')') {
            i++;
          }
          final token = raw.substring(start, i).trim();
          if (token.toUpperCase() == 'NULL') {
            tuple.add(null);
          } else {
            final asInt = int.tryParse(token);
            if (asInt != null) {
              tuple.add(asInt);
            } else {
              final asDouble = double.tryParse(token);
              tuple.add(asDouble ?? token);
            }
          }
        }

        while (i < raw.length &&
            (raw[i] == ' ' || raw[i] == '\n' || raw[i] == '\r' || raw[i] == '\t')) {
          i++;
        }
        if (i < raw.length && raw[i] == ',') {
          i++;
        } else if (i < raw.length && raw[i] == ')') {
          i++;
          break;
        }
      }
      rows.add(tuple);
    }
    return rows;
  }
}

class _ParsedInsert {
  const _ParsedInsert({
    required this.tableName,
    required this.columns,
    required this.rows,
  });

  final String tableName;
  final List<String>? columns;
  final List<List<Object?>> rows;
}
