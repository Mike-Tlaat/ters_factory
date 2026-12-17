import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../core/widgets/app_dialogs.dart';

class SettingsPasswordScreen extends ConsumerStatefulWidget {
  const SettingsPasswordScreen({super.key});

  @override
  ConsumerState<SettingsPasswordScreen> createState() => _SettingsPasswordScreenState();
}

class _SettingsPasswordScreenState extends ConsumerState<SettingsPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _isBusy = false;

  @override
  void dispose() {
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = ref.read(authControllerProvider);
    if (auth.userId == null || auth.username == null) return;

    setState(() => _isBusy = true);
    try {
      await ref.read(settingsRepositoryProvider).updateUserCredentials(
        userId: auth.userId!,
        currentPassword: _currentPassword.text.trim(),
        newUsername: auth.username!,
        newPassword: _newPassword.text.trim(),
      );
      _currentPassword.clear();
      _newPassword.clear();
      _confirmPassword.clear();
      if (mounted) showAppToast(context, message: 'تم تغيير كلمة المرور بنجاح.');
    } catch (error) {
      if (mounted) {
        showAppToast(
          context,
          message: error.toString().replaceFirst('Bad state: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('أمان الحساب وكلمة المرور')),
      body: SingleChildScrollView(
        padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
              key: _formKey,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'قم بتحديث كلمة المرور لحماية بيانات النظام والمصنع.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _currentPassword,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'كلمة المرور الحالية',
                        hintText: 'أدخل كلمة المرور الحالية...',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      validator: (value) => value == null || value.trim().isEmpty
                          ? 'جميع الحقول مطلوبة.'
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _newPassword,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'كلمة المرور الجديدة',
                        hintText: '6 أحرف أو أرقام على الأقل...',
                        prefixIcon: Icon(Icons.shield_outlined),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return 'جميع الحقول مطلوبة.';
                        if (value.trim().length < 6) {
                          return 'كلمة المرور الجديدة يجب أن تكون 6 أحرف على الأقل.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _confirmPassword,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'تأكيد كلمة المرور الجديدة',
                        hintText: 'أعد كتابة كلمة المرور الجديدة...',
                        prefixIcon: Icon(Icons.check),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return 'جميع الحقول مطلوبة.';
                        if (value.trim() != _newPassword.text.trim()) {
                          return 'كلمات المرور الجديدة غير متطابقة.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        OutlinedButton(
                          onPressed: () => context.go('/settings'),
                          child: const Text('إلغاء'),
                        ),
                        FilledButton.icon(
                          onPressed: _isBusy ? null : _save,
                          icon: const Icon(Icons.save_outlined),
                          label: const Text('تحديث كلمة المرور'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
