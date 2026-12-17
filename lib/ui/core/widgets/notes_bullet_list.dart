import 'package:flutter/material.dart';

import '../../../domain/logic/arabic_normalizer.dart';

/// Displays multi-line notes cleanly as structured bullet points matching PHP `parseNotesLines()`.
class NotesBulletList extends StatelessWidget {
  const NotesBulletList({
    super.key,
    required this.notes,
    this.emptyFallback = '-',
    this.compact = false,
  });

  final String? notes;
  final String emptyFallback;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final lines = ArabicNormalizer.parseNotesLines(notes);
    if (lines.isEmpty) {
      return Text(emptyFallback);
    }
    if (lines.length == 1) {
      return Text(lines.first);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: lines
          .map(
            (line) => Padding(
              padding: EdgeInsets.only(bottom: compact ? 2 : 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                  Flexible(child: Text(line)),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
