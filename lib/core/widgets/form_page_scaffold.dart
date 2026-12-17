import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';
import 'confirm_dialog.dart';
import 'primary_button.dart';

/// Standalone full-page scaffold shared by every Add/Edit form in the ERP.
///
/// Provides a clean [AppBar], scrollable centered [Form] (`maxWidth: 680`),
/// sticky Save/Cancel footer above the keyboard, [PopScope] unsaved-changes
/// confirmation, and desktop shortcuts (`Ctrl+S` to save, `Esc` to close).
class FormPageScaffold extends StatefulWidget {
  const FormPageScaffold({
    super.key,
    required this.title,
    required this.formKey,
    required this.onSave,
    required this.child,
    this.saveLabel = 'حفظ',
    this.cancelLabel = 'إلغاء',
    this.isSaving = false,
    this.hasUnsavedChanges = false,
    this.onCancel,
    this.headerActions,
  });

  final String title;
  final GlobalKey<FormState> formKey;
  final Future<void> Function() onSave;
  final Widget child;
  final String saveLabel;
  final String cancelLabel;
  final bool isSaving;
  final bool hasUnsavedChanges;
  final VoidCallback? onCancel;
  final List<Widget>? headerActions;

  @override
  State<FormPageScaffold> createState() => _FormPageScaffoldState();
}

class _FormPageScaffoldState extends State<FormPageScaffold> {
  bool _allowImmediatePop = false;

  Future<void> _handleAttemptPop() async {
    if (widget.isSaving) return;
    if (!widget.hasUnsavedChanges) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final l10n = AppLocalizations.of(context);
    final discard = await ConfirmDialog.show(
      context,
      title: l10n?.unsavedChangesTitle ?? 'تجاهل التغييرات؟',
      message: l10n?.unsavedChangesMessage ?? 'لديك بيانات غير محفوظة. هل تريد المغادرة دون حفظ؟',
      confirmLabel: l10n?.discardAndLeave ?? 'مغادرة دون حفظ',
      cancelLabel: l10n?.keepEditing ?? 'متابعة التعديل',
      isDanger: true,
    );
    if (discard && mounted) {
      setState(() => _allowImmediatePop = true);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return PopScope(
      canPop: _allowImmediatePop || (!widget.hasUnsavedChanges && !widget.isSaving),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleAttemptPop();
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
            if (!widget.isSaving) widget.onSave();
          },
          const SingleActivator(LogicalKeyboardKey.escape): _handleAttemptPop,
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.title),
            leading: IconButton(
              tooltip: 'رجوع',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: _handleAttemptPop,
            ),
            actions: widget.headerActions,
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppBreakpoints.formMaxWidth,
                        ),
                        child: Form(
                          key: widget.formKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: widget.child,
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(top: BorderSide(color: theme.dividerColor)),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppBreakpoints.formMaxWidth,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: widget.isSaving
                                ? null
                                : (widget.onCancel ?? _handleAttemptPop),
                            child: Text(widget.cancelLabel),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          PrimaryButton(
                            label: widget.saveLabel,
                            icon: Icons.check_rounded,
                            isLoading: widget.isSaving,
                            onPressed: widget.isSaving ? null : widget.onSave,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
