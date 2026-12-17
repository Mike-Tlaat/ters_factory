import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Standardized text input field using global [InputDecorationTheme] with faded hint text.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.focusNode,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.onFieldSubmitted,
    this.onChanged,
    this.prefixIcon,
    this.prefixText,
    this.suffixText,
    this.suffixIcon,
    this.maxLength,
    this.maxLines = 1,
    this.enabled = true,
    this.obscureText = false,
    this.autofillHints,
    this.inputFormatters,
    this.autofocus = false,
  });

  final String label;
  final String? hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;
  final IconData? prefixIcon;
  final String? prefixText;
  final String? suffixText;
  final Widget? suffixIcon;
  final int? maxLength;
  final int? maxLines;
  final bool enabled;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      validator: validator,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      onChanged: onChanged,
      maxLength: maxLength,
      maxLines: obscureText ? 1 : maxLines,
      enabled: enabled,
      obscureText: obscureText,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      autofocus: autofocus,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
        prefixText: prefixText,
        suffixText: suffixText,
        suffixIcon: suffixIcon,
      ),
    );
  }
}

/// Formatter restricting numeric fields to ASCII/Arabic-Indic digits, optional sign, and one decimal separator.
class NumericTextInputFormatter extends TextInputFormatter {
  NumericTextInputFormatter({this.allowDecimal = true, this.allowNegative = false});

  final bool allowDecimal;
  final bool allowNegative;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;

    final allowed = RegExp(
      allowNegative
          ? (allowDecimal
                ? r'^[+-]?[0-9\u0660-\u0669\u06F0-\u06F9.,\u066B]*$'
                : r'^[+-]?[0-9\u0660-\u0669\u06F0-\u06F9]*$')
          : (allowDecimal
                ? r'^[0-9\u0660-\u0669\u06F0-\u06F9.,\u066B]*$'
                : r'^[0-9\u0660-\u0669\u06F0-\u06F9]*$'),
    );
    if (!allowed.hasMatch(text)) {
      return oldValue;
    }

    if (allowDecimal) {
      final sepCount = RegExp(r'[.\u066B]').allMatches(text).length;
      if (sepCount > 1) return oldValue;
    }

    return newValue;
  }
}

/// Standardized numeric input field starting empty with a faded example hint (e.g. `0` or `0.00`).
class AppNumberField extends StatelessWidget {
  const AppNumberField({
    super.key,
    required this.label,
    this.hint = '0',
    this.controller,
    this.focusNode,
    this.validator,
    this.textInputAction,
    this.onFieldSubmitted,
    this.onChanged,
    this.prefixIcon,
    this.prefixText,
    this.suffixText,
    this.allowDecimal = true,
    this.allowNegative = false,
    this.enabled = true,
    this.maxLength,
  });

  final String label;
  final String hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;
  final IconData? prefixIcon;
  final String? prefixText;
  final String? suffixText;
  final bool allowDecimal;
  final bool allowNegative;
  final bool enabled;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      label: label,
      hint: hint,
      controller: controller,
      focusNode: focusNode,
      validator: validator,
      keyboardType: TextInputType.numberWithOptions(
        decimal: allowDecimal,
        signed: allowNegative,
      ),
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      onChanged: onChanged,
      prefixIcon: prefixIcon,
      prefixText: prefixText,
      suffixText: suffixText,
      enabled: enabled,
      maxLength: maxLength,
      inputFormatters: [
        NumericTextInputFormatter(
          allowDecimal: allowDecimal,
          allowNegative: allowNegative,
        ),
      ],
    );
  }
}
