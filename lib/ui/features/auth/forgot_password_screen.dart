import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/repositories.dart';
import '../../core/widgets/app_dialogs.dart';

/// Password reset screen verifying registered factory name and username (`forgot_password.php`).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _factoryCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _factoryCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .resetPasswordWithFactoryVerification(
            username: _usernameCtrl.text,
            factoryName: _factoryCtrl.text,
            newPassword: _newPassCtrl.text,
          );
      if (!mounted) return;
      showAppToast(context, message: 'تم تحديث كلمة المرور بنجاح');
      context.go('/login');
    } catch (e) {
      if (!mounted) return;
      showAppToast(context, message: e.toString().replaceFirst('Bad state: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('استعادة كلمة المرور'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/login'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'أدخل اسم المستخدم واسم المصنع المسجل في الإعدادات للتحقق وإعادة تعيين كلمة المرور.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _usernameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'اسم المستخدم',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'أدخل اسم المستخدم' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _factoryCtrl,
                          decoration: const InputDecoration(
                            labelText: 'اسم المصنع المسجل',
                            prefixIcon: Icon(Icons.factory_outlined),
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'أدخل اسم المصنع' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _newPassCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'كلمة المرور الجديدة',
                            prefixIcon: Icon(Icons.lock_reset_rounded),
                          ),
                          validator: (v) =>
                              (v == null || v.isEmpty) ? 'أدخل كلمة المرور الجديدة' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _confirmPassCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'تأكيد كلمة المرور',
                            prefixIcon: Icon(Icons.verified_user_outlined),
                          ),
                          validator: (v) =>
                              v != _newPassCtrl.text ? 'كلمتا المرور غير متطابقتين' : null,
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: _saving ? null : _submit,
                          icon: const Icon(Icons.save_rounded),
                          label: const Text('حفظ كلمة المرور الجديدة'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
