import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../input/vietnamese_telex.dart';

/// Text field that types Vietnamese Telex on an English keyboard.
class VietnameseTextField extends StatelessWidget {
  const VietnameseTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.enabled,
    this.decoration,
    this.style,
    this.cursorColor,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.inputFormatters,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool? enabled;
  final InputDecoration? decoration;
  final TextStyle? style;
  final Color? cursorColor;
  final int? maxLength;
  final int? maxLines;
  final int? minLines;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    focusNode: focusNode,
    enabled: enabled,
    decoration: decoration,
    style: style,
    cursorColor: cursorColor,
    maxLength: maxLength,
    maxLines: maxLines,
    minLines: minLines,
    textInputAction: textInputAction,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    keyboardType: keyboardType ?? TextInputType.text,
    textCapitalization: TextCapitalization.none,
    autocorrect: false,
    enableSuggestions: false,
    smartDashesType: SmartDashesType.disabled,
    smartQuotesType: SmartQuotesType.disabled,
    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
    inputFormatters: [
      const VietnameseTelexFormatter(),
      ...?inputFormatters,
    ],
  );
}

class VietnameseTextFormField extends StatelessWidget {
  const VietnameseTextFormField({
    super.key,
    this.controller,
    this.enabled,
    this.decoration,
    this.textInputAction,
    this.autofillHints,
    this.validator,
    this.maxLength,
    this.minLines,
    this.maxLines = 1,
    this.keyboardType,
  });

  final TextEditingController? controller;
  final bool? enabled;
  final InputDecoration? decoration;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final FormFieldValidator<String>? validator;
  final int? maxLength;
  final int? minLines;
  final int? maxLines;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    enabled: enabled,
    decoration: decoration,
    textInputAction: textInputAction,
    autofillHints: autofillHints,
    validator: validator,
    maxLength: maxLength,
    minLines: minLines,
    maxLines: maxLines,
    keyboardType: keyboardType ?? TextInputType.text,
    textCapitalization: TextCapitalization.none,
    autocorrect: false,
    enableSuggestions: false,
    smartDashesType: SmartDashesType.disabled,
    smartQuotesType: SmartQuotesType.disabled,
    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
    inputFormatters: const [VietnameseTelexFormatter()],
  );
}
