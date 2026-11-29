import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/common_button.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/dialog.dart';
import 'package:prism_ui/l10n.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/surface.dart';
import 'package:prism_ui/text_field.dart';
import 'package:prism_ui/theme_data.dart';

class InputDialog extends StatefulWidget {
  final String title;
  final String value;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputType? keyboardType;

  const InputDialog({
    super.key,
    required this.title,
    required this.value,
    this.inputFormatters,
    this.keyboardType,
  });

  @override
  State<InputDialog> createState() => _InputDialogState();
}

class _InputDialogState extends State<InputDialog> {
  late final _textController = TextEditingController(text: widget.value);

  void _handleUpdate() =>
      Navigator.of(context).pop<String>(_textController.value.text);

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = UiLocalizations.of(context);
    return AlertDialog(
      title: widget.title,
      hasFields: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(localizations.cancel),
        ),
        TextButton(onPressed: _handleUpdate, child: Text(localizations.submit)),
      ],
      child: TextField(
        inputFormatters: widget.inputFormatters,
        keyboardType: widget.keyboardType ?? TextInputType.url,
        maxLines: null,
        minLines: 1,
        controller: _textController,
        onSubmitted: (_) => _handleUpdate(),
        autofillHints: null,
      ),
    );
  }
}

/// For a field with no grouped row to sit in.
class FilledInputTheme extends StatelessWidget {
  const FilledInputTheme({
    super.key,
    this.borderRadius = AppRadius.full,
    this.contentPadding,
    this.fillColor,
    required this.child,
  });

  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? contentPadding;

  /// In place of the raised surface's.
  final Color? fillColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final shape = AppShape.input.copyWith(borderRadius: borderRadius);
    final none = shape.copyWith(borderSide: BorderSide.none);
    return InputDecorationTheme(
      data: InputDecorationTheme.of(context).copyWith(
        filled: true,
        fillColor: fillColor ?? context.raisedSurfaceLevel.colorOf(colorScheme),
        hoverColor: Colors.transparent,
        contentPadding: contentPadding,
        border: none,
        enabledBorder: none,
        disabledBorder: none,
        focusedBorder: shape.copyWith(
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
      ),
      child: child,
    );
  }
}
