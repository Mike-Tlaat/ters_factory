import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/repositories.dart';
import '../../../domain/logic/formatters.dart';
import '../../../domain/logic/payroll_calculator.dart';
import '../../core/widgets/app_dialogs.dart';

/// Standalone Add/Edit page for Employees.
class EmployeeFormPage extends ConsumerStatefulWidget {
  const EmployeeFormPage({super.key, this.existing});

  final EmployeeRecord? existing;

  @override
  ConsumerState<EmployeeFormPage> createState() => _EmployeeFormPageState();
}

class _EmployeeFormPageState extends ConsumerState<EmployeeFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _hoursFocus = FocusNode();
  final _salaryFocus = FocusNode();
  final _transportFocus = FocusNode();
  final _overtimeFocus = FocusNode();
  final _jobFocus = FocusNode();
  final _addressFocus = FocusNode();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _hoursCtrl;
  late final TextEditingController _salaryCtrl;
  late final TextEditingController _transportCtrl;
  late final TextEditingController _overtimeCtrl;
  late final TextEditingController _jobCtrl;
  late final TextEditingController _addressCtrl;

  late String _empType;
  late String _gender;
  late String _salaryType;
  late String _regularPayoutType;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _hoursCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.workingHours) : '',
    );
    _salaryCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.dailySalary) : '',
    );
    _transportCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.transportAmount) : '',
    );
    _overtimeCtrl = TextEditingController(
      text: e?.overtimeHourlyRate != null ? AppFormatters.formatNumber(e!.overtimeHourlyRate!) : '',
    );
    _jobCtrl = TextEditingController(text: e?.jobTitle ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');

    _empType = e?.employeeType ?? 'regular';
    _gender = e?.gender ?? 'male';
    _salaryType = e?.salaryType ?? 'regular';
    _regularPayoutType = e?.regularPayoutType ?? 'custom';
  }

  @override
  void dispose() {
    _nameFocus.dispose();
    _phoneFocus.dispose();
    _hoursFocus.dispose();
    _salaryFocus.dispose();
    _transportFocus.dispose();
    _overtimeFocus.dispose();
    _jobFocus.dispose();
    _addressFocus.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _hoursCtrl.dispose();
    _salaryCtrl.dispose();
    _transportCtrl.dispose();
    _overtimeCtrl.dispose();
    _jobCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  void _recomputeDefaultOvertime() {
    if (_empType == 'production') return;
    final d = AppFormatters.parseNumber(_salaryCtrl.text) ?? 0;
    final h = AppFormatters.parseNumber(_hoursCtrl.text) ?? 8;
    final def = PayrollCalculator.defaultOvertimeRate(
      employeeType: _empType,
      dailySalary: d,
      workingHours: h,
    );
    if (def != null && _overtimeCtrl.text.trim().isEmpty && d > 0) {
      _overtimeCtrl.text = AppFormatters.formatNumber(def);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _nameFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(hrRepositoryProvider)
          .saveEmployee(
            existingId: widget.existing?.id,
            name: _nameCtrl.text,
            phone: _phoneCtrl.text,
            workingHours: AppFormatters.parseNumber(_hoursCtrl.text) ?? 8,
            dailySalary: AppFormatters.parseNumber(_salaryCtrl.text) ?? 0,
            address: _addressCtrl.text,
            jobTitle: _jobCtrl.text,
            overtimeHourlyRate: _overtimeCtrl.text.trim().isEmpty
                ? null
                : AppFormatters.parseNumber(_overtimeCtrl.text),
            employeeType: _empType,
            transportAmount: AppFormatters.parseNumber(_transportCtrl.text) ?? 0,
            gender: _gender,
            salaryType: _salaryType,
            regularPayoutType: _regularPayoutType,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ بيانات العامل بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ بيانات العامل: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل بيانات: ${widget.existing!.name}' : 'إضافة عامل جديد',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'البيانات الأساسية'),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'الاسم الكامل *',
                  hint: 'مثال: أحمد محمد علي',
                  controller: _nameCtrl,
                  focusNode: _nameFocus,
                  autofocus: !isEdit,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم العامل' : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: 'رقم الهاتف',
                  hint: '01xxxxxxxxx',
                  controller: _phoneCtrl,
                  focusNode: _phoneFocus,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) => _hoursFocus.requestFocus(),
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _empType,
                  decoration: const InputDecoration(labelText: 'تصنيف العمل'),
                  items: const [
                    DropdownMenuItem(
                      value: 'regular',
                      child: Text('عامل عادي (له إضافي)'),
                    ),
                    DropdownMenuItem(
                      value: 'production',
                      child: Text('عامل إنتاج (بدون إضافي)'),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _empType = v ?? 'regular';
                      _dirty = true;
                      if (_empType == 'regular') _recomputeDefaultOvertime();
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _gender,
                  decoration: const InputDecoration(labelText: 'النوع'),
                  items: const [
                    DropdownMenuItem(value: 'male', child: Text('ذكر')),
                    DropdownMenuItem(value: 'female', child: Text('أنثى')),
                  ],
                  onChanged: (v) => setState(() {
                    _gender = v ?? 'male';
                    _dirty = true;
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'الأجر والساعات ونظام الصرف'),
                const SizedBox(height: AppSpacing.md),
                AppNumberField(
                  label: 'ساعات العمل اليومية',
                  hint: '8',
                  controller: _hoursCtrl,
                  focusNode: _hoursFocus,
                  suffixText: 'ساعة',
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) => _salaryFocus.requestFocus(),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppNumberField(
                  label: 'اليومية',
                  hint: '0.00',
                  controller: _salaryCtrl,
                  focusNode: _salaryFocus,
                  suffixText: 'ج.م',
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) => _transportFocus.requestFocus(),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppNumberField(
                  label: 'بدل مواصلات يومي',
                  hint: '0.00',
                  controller: _transportCtrl,
                  focusNode: _transportFocus,
                  suffixText: 'ج.م',
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) =>
                      (_empType == 'regular' ? _overtimeFocus : _jobFocus).requestFocus(),
                ),
                if (_empType == 'regular') ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppNumberField(
                    label: 'أجر ساعة الإضافي (تلقائي 1.5x إذا تُرك فارغاً)',
                    hint: '0.00',
                    controller: _overtimeCtrl,
                    focusNode: _overtimeFocus,
                    suffixText: 'ج.م',
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _dirty = true),
                    onFieldSubmitted: (_) => _jobFocus.requestFocus(),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _salaryType,
                  decoration: const InputDecoration(labelText: 'نظام الراتب'),
                  items: const [
                    DropdownMenuItem(
                      value: 'regular',
                      child: Text('منتظم (يومي + حضور)'),
                    ),
                    DropdownMenuItem(
                      value: 'fixed',
                      child: Text('راتب ثابت شهري/أسبوعي'),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    _salaryType = v ?? 'regular';
                    _dirty = true;
                  }),
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _regularPayoutType,
                  decoration: const InputDecoration(labelText: 'دورية الصرف الافتراضية'),
                  items: const [
                    DropdownMenuItem(
                      value: 'custom',
                      child: Text('نطاق مخصص / أسبوعي'),
                    ),
                    DropdownMenuItem(value: 'week', child: Text('أسبوعي')),
                    DropdownMenuItem(value: 'month', child: Text('شهري')),
                  ],
                  onChanged: (v) => setState(() {
                    _regularPayoutType = v ?? 'custom';
                    _dirty = true;
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'معلومات إضافية'),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'المسمى الوظيفي',
                  hint: 'مثال: خياط أو مكوجي',
                  controller: _jobCtrl,
                  focusNode: _jobFocus,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) => _addressFocus.requestFocus(),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: 'العنوان',
                  hint: 'العنوان بالتفصيل',
                  controller: _addressCtrl,
                  focusNode: _addressFocus,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) => _submit(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Standalone Bulk Adjust page for selected employees.
class EmployeeBulkAdjustPage extends ConsumerStatefulWidget {
  const EmployeeBulkAdjustPage({super.key, required this.employeeIds});

  final List<String> employeeIds;

  @override
  ConsumerState<EmployeeBulkAdjustPage> createState() => _EmployeeBulkAdjustPageState();
}

class _EmployeeBulkAdjustPageState extends ConsumerState<EmployeeBulkAdjustPage> {
  final _formKey = GlobalKey<FormState>();
  final _salFocus = FocusNode();
  final _hrsFocus = FocusNode();
  final _otFocus = FocusNode();
  final _salaryDeltaCtrl = TextEditingController();
  final _hoursDeltaCtrl = TextEditingController();
  final _overtimeDeltaCtrl = TextEditingController();
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _salFocus.dispose();
    _hrsFocus.dispose();
    _otFocus.dispose();
    _salaryDeltaCtrl.dispose();
    _hoursDeltaCtrl.dispose();
    _overtimeDeltaCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(hrRepositoryProvider)
          .bulkAdjustEmployees(
            employeeIds: widget.employeeIds,
            salaryDelta: AppFormatters.parseNumber(_salaryDeltaCtrl.text) ?? 0,
            hoursDelta: AppFormatters.parseNumber(_hoursDeltaCtrl.text) ?? 0,
            overtimeDelta: AppFormatters.parseNumber(_overtimeDeltaCtrl.text) ?? 0,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم تحديث بيانات المحددين بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر التحديث الجماعي: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'تعديل جماعي لـ ${widget.employeeIds.length} عامل',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      saveLabel: 'تطبيق على المحددين',
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: 'قيمة الزيادة (+) أو النقص (-)',
              subtitle: 'الحقول الفارغة لن تغيّر القيمة الحالية',
            ),
            const SizedBox(height: AppSpacing.md),
            AppNumberField(
              label: 'تعديل اليومية (+/- ج.م)',
              hint: '0',
              allowNegative: true,
              controller: _salaryDeltaCtrl,
              focusNode: _salFocus,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _hrsFocus.requestFocus(),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'تعديل ساعات العمل (+/- ساعة)',
              hint: '0',
              allowNegative: true,
              controller: _hoursDeltaCtrl,
              focusNode: _hrsFocus,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _otFocus.requestFocus(),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'تعديل سعر ساعة الإضافي (+/- ج.م)',
              hint: '0',
              allowNegative: true,
              controller: _overtimeDeltaCtrl,
              focusNode: _otFocus,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Standalone Add/Edit page for Manual Attendance entries.
class AttendanceFormPage extends ConsumerStatefulWidget {
  const AttendanceFormPage({
    super.key,
    required this.employees,
    this.existing,
  });

  final List<EmployeeRecord> employees;
  final AttendanceRecord? existing;

  @override
  ConsumerState<AttendanceFormPage> createState() => _AttendanceFormPageState();
}

class _AttendanceFormPageState extends ConsumerState<AttendanceFormPage> {
  final _formKey = GlobalKey<FormState>();
  late String _selectedEmpId;
  late DateTime _checkInDt;
  DateTime? _checkOutDt;
  late bool _missingCheckout;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _selectedEmpId = widget.employees.any((emp) => emp.id == e?.employeeId)
        ? e!.employeeId!
        : widget.employees.first.id;
    _checkInDt = AppFormatters.parseFlexibleDateTime(e?.checkIn) ?? DateTime.now();
    _checkOutDt = e?.checkOut != null
        ? AppFormatters.parseFlexibleDateTime(e!.checkOut)
        : DateTime.now().add(const Duration(hours: 8));
    _missingCheckout = _checkOutDt == null || e?.checkIn == e?.checkOut;
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(hrRepositoryProvider)
          .saveAttendance(
            existingId: widget.existing?.id,
            employeeId: _selectedEmpId,
            checkIn: _checkInDt,
            checkOut: _missingCheckout ? null : _checkOutDt,
            attendanceType: 'present',
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ الحضور وحساب التأخير والإضافي');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ الحضور: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل سجل الحضور' : 'تسجيل حضور يدوي',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      saveLabel: 'حفظ وحساب الساعات',
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات الحضور والانصراف'),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _selectedEmpId,
              decoration: const InputDecoration(labelText: 'العامل'),
              items: widget.employees
                  .map(
                    (e) => DropdownMenuItem(
                      value: e.id,
                      child: Text('${e.id} - ${e.name}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _selectedEmpId = v ?? _selectedEmpId;
                _dirty = true;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.login),
              title: Text('وقت الحضور: ${AppFormatters.formatDateTime(_checkInDt)}'),
              trailing: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _checkInDt,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    locale: const Locale('ar'),
                  );
                  if (d != null && context.mounted) {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(_checkInDt),
                    );
                    if (mounted) {
                      setState(() {
                        _checkInDt = DateTime(
                          d.year,
                          d.month,
                          d.day,
                          t?.hour ?? _checkInDt.hour,
                          t?.minute ?? _checkInDt.minute,
                        );
                        _dirty = true;
                      });
                    }
                  }
                },
                child: const Text('تحديد'),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('بدون بصمة انصراف (خصم يوم تأخير)'),
              value: _missingCheckout,
              onChanged: (v) => setState(() {
                _missingCheckout = v ?? false;
                _dirty = true;
              }),
            ),
            if (!_missingCheckout)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.logout),
                title: Text(
                  'وقت الانصراف: ${AppFormatters.formatDateTime(_checkOutDt ?? _checkInDt)}',
                ),
                trailing: TextButton(
                  onPressed: () async {
                    final base = _checkOutDt ?? _checkInDt;
                    final d = await showDatePicker(
                      context: context,
                      initialDate: base,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                      locale: const Locale('ar'),
                    );
                    if (d != null && context.mounted) {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(base),
                      );
                      if (mounted) {
                        setState(() {
                          _checkOutDt = DateTime(
                            d.year,
                            d.month,
                            d.day,
                            t?.hour ?? base.hour,
                            t?.minute ?? base.minute,
                          );
                          _dirty = true;
                        });
                      }
                    }
                  },
                  child: const Text('تحديد'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Standalone page to grant Paid Leave over a date range for selected workers.
class PaidLeaveFormPage extends ConsumerStatefulWidget {
  const PaidLeaveFormPage({super.key, required this.employees});

  final List<EmployeeRecord> employees;

  @override
  ConsumerState<PaidLeaveFormPage> createState() => _PaidLeaveFormPageState();
}

class _PaidLeaveFormPageState extends ConsumerState<PaidLeaveFormPage> {
  final _formKey = GlobalKey<FormState>();
  final Set<String> _selectedEmps = <String>{};
  DateTime _leaveStart = DateTime.now();
  DateTime _leaveEnd = DateTime.now();
  bool _dirty = false;
  bool _saving = false;

  Future<void> _submit() async {
    if (_selectedEmps.isEmpty) {
      showAppToast(
        context,
        message: 'اختر عاملاً واحداً على الأقل لمنح الإجازة',
        isError: true,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final count = await ref
          .read(hrRepositoryProvider)
          .grantPaidLeaveRange(
            employeeIds: _selectedEmps.toList(),
            startDate: _leaveStart,
            endDate: _leaveEnd,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم تسجيل $count يوم إجازة مدفوعة');
    } catch (e) {
      if (mounted) showAppToast(context, message: e.toString(), isError: true);
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'منح إجازة مدفوعة الأجر',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      saveLabel: 'تسجيل الإجازة',
      onSave: _submit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'نطاق الإجازة'),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _leaveStart,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                          locale: const Locale('ar'),
                        );
                        if (d != null) {
                          setState(() {
                            _leaveStart = d;
                            _dirty = true;
                          });
                        }
                      },
                      icon: const Icon(Icons.date_range),
                      label: Text('من: ${AppFormatters.formatDate(_leaveStart)}'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _leaveEnd,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                          locale: const Locale('ar'),
                        );
                        if (d != null) {
                          setState(() {
                            _leaveEnd = d;
                            _dirty = true;
                          });
                        }
                      },
                      icon: const Icon(Icons.date_range),
                      label: Text('إلى: ${AppFormatters.formatDate(_leaveEnd)}'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: 'اختر العمال المستحقين (${_selectedEmps.length})',
                  trailing: TextButton(
                    onPressed: () => setState(() {
                      if (_selectedEmps.length == widget.employees.length) {
                        _selectedEmps.clear();
                      } else {
                        _selectedEmps.addAll(widget.employees.map((e) => e.id));
                      }
                      _dirty = true;
                    }),
                    child: Text(
                      _selectedEmps.length == widget.employees.length
                          ? 'إلغاء تحديد الكل'
                          : 'تحديد الكل',
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                ...widget.employees.map(
                  (e) => CheckboxListTile(
                    dense: true,
                    value: _selectedEmps.contains(e.id),
                    title: Text('${e.id} - ${e.name}'),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedEmps.add(e.id);
                        } else {
                          _selectedEmps.remove(e.id);
                        }
                        _dirty = true;
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Standalone Add/Edit page for Hourly Deduction / Permission requests.
class DeductionRequestFormPage extends ConsumerStatefulWidget {
  const DeductionRequestFormPage({
    super.key,
    required this.employees,
    this.existing,
  });

  final List<EmployeeRecord> employees;
  final DeductionRequestRecord? existing;

  @override
  ConsumerState<DeductionRequestFormPage> createState() => _DeductionRequestFormPageState();
}

class _DeductionRequestFormPageState extends ConsumerState<DeductionRequestFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _fromFocus = FocusNode();
  final _toFocus = FocusNode();
  final _notesFocus = FocusNode();

  late String _empId;
  late DateTime _date;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;
  late final TextEditingController _notesCtrl;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _empId = widget.employees.any((emp) => emp.id == e?.employeeId)
        ? e!.employeeId
        : widget.employees.first.id;
    _date = DateTime.tryParse(e?.date ?? '') ?? DateTime.now();
    _fromCtrl = TextEditingController(text: e?.deductFrom ?? '');
    _toCtrl = TextEditingController(text: e?.deductTo ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _fromFocus.dispose();
    _toFocus.dispose();
    _notesFocus.dispose();
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _fromFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(hrRepositoryProvider)
          .saveDeductionRequest(
            existingId: widget.existing?.id,
            employeeId: _empId,
            date: _date,
            deductFrom: _fromCtrl.text.trim(),
            deductTo: _toCtrl.text.trim(),
            notes: _notesCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ إذن خصم الساعات بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          message: e.toString().replaceFirst('Bad state: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل إذن خصم ساعات' : 'تسجيل إذن خصم ساعات',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات الإذن'),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _empId,
              decoration: const InputDecoration(labelText: 'العامل'),
              items: widget.employees
                  .map(
                    (e) => DropdownMenuItem(
                      value: e.id,
                      child: Text('${e.id} - ${e.name}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _empId = v ?? _empId;
                _dirty = true;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text('تاريخ الحضور: ${AppFormatters.formatDate(_date)}'),
              trailing: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    locale: const Locale('ar'),
                  );
                  if (d != null) {
                    setState(() {
                      _date = d;
                      _dirty = true;
                    });
                  }
                },
                child: const Text('تغيير'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'من الساعة (HH:mm) *',
              hint: '12:00',
              controller: _fromCtrl,
              focusNode: _fromFocus,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _toFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل وقت البداية' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'إلى الساعة (HH:mm) *',
              hint: '14:00',
              controller: _toCtrl,
              focusNode: _toFocus,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _notesFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل وقت النهاية' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'السبب / ملاحظات',
              hint: 'مثال: ظرف شخصي',
              controller: _notesCtrl,
              focusNode: _notesFocus,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Standalone Add/Edit page for Employee Advances.
class EmployeeAdvanceFormPage extends ConsumerStatefulWidget {
  const EmployeeAdvanceFormPage({
    super.key,
    required this.employees,
    this.existing,
  });

  final List<EmployeeRecord> employees;
  final EmployeeAdvanceRecord? existing;

  @override
  ConsumerState<EmployeeAdvanceFormPage> createState() => _EmployeeAdvanceFormPageState();
}

class _EmployeeAdvanceFormPageState extends ConsumerState<EmployeeAdvanceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountFocus = FocusNode();
  final _notesFocus = FocusNode();

  late String _empId;
  late String _type;
  late String _repayMethod;
  late DateTime _advDate;
  late DateTime _salDeductionDate;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _notesCtrl;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _empId = widget.employees.any((emp) => emp.id == e?.employeeId)
        ? e!.employeeId!
        : widget.employees.first.id;
    _type = e?.type ?? 'take';
    _repayMethod = e?.repayMethod ?? 'cash';
    _advDate = AppFormatters.parseFlexibleDateTime(e?.date) ?? DateTime.now();
    _salDeductionDate = DateTime.tryParse(e?.salaryDeductionDate ?? '') ?? DateTime.now();
    _amountCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.amount) : '',
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _amountFocus.dispose();
    _notesFocus.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _amountFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      final amount = AppFormatters.parseNumber(_amountCtrl.text) ?? -1;
      await ref
          .read(hrRepositoryProvider)
          .saveEmployeeAdvance(
            existingId: widget.existing?.id,
            employeeId: _empId,
            amount: amount,
            type: _type,
            repayMethod: _repayMethod,
            salaryDeductionDate: AppFormatters.formatDate(_salDeductionDate),
            dateStr: AppFormatters.formatDateTime(_advDate),
            notes: _notesCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(
        context,
        message: 'تم حفظ سلفة العامل وتحديث الخزينة/الراتب',
      );
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ السلفة: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل سلفة عامل' : 'حركة سلفة عامل جديدة',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'تفاصيل السلفة'),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _empId,
              decoration: const InputDecoration(labelText: 'العامل'),
              items: widget.employees
                  .map(
                    (e) => DropdownMenuItem(
                      value: e.id,
                      child: Text('${e.id} - ${e.name}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _empId = v ?? _empId;
                _dirty = true;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'العملية'),
              items: const [
                DropdownMenuItem(
                  value: 'take',
                  child: Text('صرف سلفة للعامل (من الخزينة)'),
                ),
                DropdownMenuItem(
                  value: 'repay',
                  child: Text('سداد / رد سلفة'),
                ),
              ],
              onChanged: (v) => setState(() {
                _type = v ?? 'take';
                _dirty = true;
              }),
            ),
            if (_type == 'repay') ...[
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: _repayMethod,
                decoration: const InputDecoration(labelText: 'طريقة السداد'),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('رد نقدي للخزينة')),
                  DropdownMenuItem(
                    value: 'salary',
                    child: Text('خصم تلقائي من الراتب'),
                  ),
                ],
                onChanged: (v) => setState(() {
                  _repayMethod = v ?? 'cash';
                  _dirty = true;
                }),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'المبلغ *',
              hint: '0.00',
              controller: _amountCtrl,
              focusNode: _amountFocus,
              suffixText: 'ج.م',
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _notesFocus.requestFocus(),
              validator: (v) {
                final amt = AppFormatters.parseNumber(v ?? '');
                if (amt == null || amt <= 0) return 'أدخل مبلغاً أكبر من صفر';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text('تاريخ الحركة: ${AppFormatters.formatDateTime(_advDate)}'),
              trailing: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _advDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    locale: const Locale('ar'),
                  );
                  if (d != null && mounted) {
                    setState(() {
                      _advDate = DateTime(
                        d.year,
                        d.month,
                        d.day,
                        _advDate.hour,
                        _advDate.minute,
                      );
                      _dirty = true;
                    });
                  }
                },
                child: const Text('تغيير'),
              ),
            ),
            if (_type == 'repay' && _repayMethod == 'salary')
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(
                  'تاريخ الخصم من الراتب: ${AppFormatters.formatDate(_salDeductionDate)}',
                ),
                trailing: TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _salDeductionDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                      locale: const Locale('ar'),
                    );
                    if (d != null && mounted) {
                      setState(() {
                        _salDeductionDate = d;
                        _dirty = true;
                      });
                    }
                  },
                  child: const Text('تغيير'),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'ملاحظات',
              hint: 'بيان اختياري...',
              controller: _notesCtrl,
              focusNode: _notesFocus,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Standalone page for adding a Bonus or Deduction to Payroll.
class SalaryTransactionFormPage extends ConsumerStatefulWidget {
  const SalaryTransactionFormPage({
    super.key,
    required this.employeeId,
    required this.employeeName,
    required this.isFixed,
    this.defaultCycle = 1,
  });

  final String employeeId;
  final String employeeName;
  final bool isFixed;
  final int defaultCycle;

  @override
  ConsumerState<SalaryTransactionFormPage> createState() => _SalaryTransactionFormPageState();
}

class _SalaryTransactionFormPageState extends ConsumerState<SalaryTransactionFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountFocus = FocusNode();
  final _notesFocus = FocusNode();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _type = 'bonus';
  late int _cycleNo;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _cycleNo = widget.defaultCycle;
  }

  @override
  void dispose() {
    _amountFocus.dispose();
    _notesFocus.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _amountFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      final amount = AppFormatters.parseNumber(_amountCtrl.text) ?? -1;
      final hrRepo = ref.read(hrRepositoryProvider);
      final dateStr = AppFormatters.formatDate(DateTime.now());
      if (widget.isFixed) {
        await hrRepo.addFixedSalaryTransaction(
          employeeId: widget.employeeId,
          type: _type,
          cycleNo: _cycleNo,
          amount: amount,
          dateStr: dateStr,
          notes: _notesCtrl.text,
        );
      } else {
        await hrRepo.addSalaryTransaction(
          employeeId: widget.employeeId,
          type: _type,
          amount: amount,
          dateStr: dateStr,
          notes: _notesCtrl.text,
        );
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تمت إضافة حركة الراتب بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر إضافة الحركة: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'حركة راتب: ${widget.employeeName}',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      saveLabel: 'إضافة',
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'تفاصيل المكافأة أو الخصم'),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'bonus', label: Text('مكافأة (+)')),
                ButtonSegment(value: 'deduction', label: Text('خصم (-)')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _dirty = true;
              }),
            ),
            if (widget.isFixed) ...[
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                initialValue: _cycleNo,
                decoration: const InputDecoration(labelText: 'رقم الدورة (1..4)'),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('الدورة 1')),
                  DropdownMenuItem(value: 2, child: Text('الدورة 2')),
                  DropdownMenuItem(value: 3, child: Text('الدورة 3')),
                  DropdownMenuItem(value: 4, child: Text('الدورة 4')),
                ],
                onChanged: (v) => setState(() {
                  _cycleNo = v ?? 1;
                  _dirty = true;
                }),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'المبلغ *',
              hint: '0.00',
              controller: _amountCtrl,
              focusNode: _amountFocus,
              suffixText: 'ج.م',
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _notesFocus.requestFocus(),
              validator: (v) {
                final amt = AppFormatters.parseNumber(v ?? '');
                if (amt == null || amt <= 0) return 'أدخل مبلغاً أكبر من صفر';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'البيان / السبب',
              hint: 'مثال: مكافأة التزام',
              controller: _notesCtrl,
              focusNode: _notesFocus,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Standalone page for enrolling an employee in the Fixed Salary program.
class FixedSalaryEnrollFormPage extends ConsumerStatefulWidget {
  const FixedSalaryEnrollFormPage({super.key, required this.employees});

  final List<EmployeeRecord> employees;

  @override
  ConsumerState<FixedSalaryEnrollFormPage> createState() => _FixedSalaryEnrollFormPageState();
}

class _FixedSalaryEnrollFormPageState extends ConsumerState<FixedSalaryEnrollFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountFocus = FocusNode();
  final _notesFocus = FocusNode();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late String _empId;
  String _payoutType = 'month';
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _empId = widget.employees.first.id;
  }

  @override
  void dispose() {
    _amountFocus.dispose();
    _notesFocus.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _amountFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      final amount = AppFormatters.parseNumber(_amountCtrl.text) ?? -1;
      await ref
          .read(hrRepositoryProvider)
          .enrollFixedSalaryEmployee(
            employeeId: _empId,
            fixedSalaryAmount: amount,
            payoutType: _payoutType,
            notes: _notesCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم تسجيل الموظف في المرتب الثابت');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر التسجيل: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'تسجيل عامل في نظام المرتب الثابت',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'تفاصيل المرتب الثابت'),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _empId,
              decoration: const InputDecoration(labelText: 'العامل'),
              items: widget.employees
                  .map(
                    (e) => DropdownMenuItem(
                      value: e.id,
                      child: Text('${e.id} - ${e.name}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _empId = v ?? _empId;
                _dirty = true;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'إجمالي المرتب الشهري الثابت *',
              hint: '0.00',
              controller: _amountCtrl,
              focusNode: _amountFocus,
              suffixText: 'ج.م',
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _notesFocus.requestFocus(),
              validator: (v) {
                final amt = AppFormatters.parseNumber(v ?? '');
                if (amt == null || amt <= 0) return 'أدخل مبلغاً أكبر من صفر';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _payoutType,
              decoration: const InputDecoration(labelText: 'نظام الصرف'),
              items: const [
                DropdownMenuItem(
                  value: 'month',
                  child: Text('شهري (دفعة واحدة)'),
                ),
                DropdownMenuItem(
                  value: 'custom',
                  child: Text('نصف شهري (دفعتين)'),
                ),
                DropdownMenuItem(
                  value: 'week',
                  child: Text('أسبوعي (4 دفعات)'),
                ),
              ],
              onChanged: (v) => setState(() {
                _payoutType = v ?? 'month';
                _dirty = true;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'ملاحظات',
              hint: 'بيان اختياري...',
              controller: _notesCtrl,
              focusNode: _notesFocus,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
    );
  }
}
