import 'package:juanjuan/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

class FormRow extends StatelessWidget {
  static const _spacing = 16.0;
  static const _titleMaxLines = 2;
  static const _titleMaxWidthFactor = 0.5;

  final String title;
  final TextStyle? titleStyle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onPressed;

  const FormRow({
    super.key,
    required this.title,
    this.titleStyle,
    this.leading,
    this.trailing,
    this.onPressed,
  });

  Widget _buildTitle(double maxWidth) {
    final text = TooltipLabel(
      title,
      style: titleStyle,
      maxLines: _titleMaxLines,
    );
    if (trailing == null) {
      return Flexible(child: text);
    }
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: (maxWidth - _spacing) * _titleMaxWidthFactor,
      ),
      child: text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DecorationListItem(
      onPressed: onPressed,
      minVerticalPadding: trailing == null ? null : 0,
      leading: leading,
      title: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: _spacing,
            children: [
              _buildTitle(constraints.maxWidth),
              if (trailing != null)
                Flexible(
                  child: IconTheme(
                    data: IconThemeData(
                      size: 16.ap(context),
                      color: context.colorScheme.onSurface.opacity60,
                    ),
                    child: Container(
                      alignment: Alignment.centerRight,
                      height: MeasureScope.of(context).listRowHeight,
                      child: DefaultTextStyle.merge(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        child: trailing!,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A bare text field set against the end of a [FormRow], as iOS and macOS set
/// one in a grouped form; the row's focus ring is the only outline it gets.
class FormRowTextField extends StatelessWidget {
  static const _cursorWidth = 2.0;

  // RenderEditable's caret gap plus cursor, which it keeps clear past the text.
  static const _caretMargin = 1 + _cursorWidth;

  final TextEditingController? controller;
  final String? hintText;

  const FormRowTextField({super.key, this.controller, this.hintText});

  @override
  Widget build(BuildContext context) {
    final towardEnd = switch (Directionality.of(context)) {
      TextDirection.ltr => 1.0,
      TextDirection.rtl => -1.0,
    };
    return Transform.translate(
      offset: Offset(_caretMargin * towardEnd, 0),
      child: _buildField(context),
    );
  }

  Widget _buildField(BuildContext context) {
    final hintText = this.hintText;
    return TextField(
      controller: controller,
      textAlign: TextAlign.end,
      cursorWidth: _cursorWidth,
      autofillHints: null,
      decoration: InputDecoration.collapsed(
        hint: hintText == null
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(end: _caretMargin),
                child: Text(
                  hintText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: AppTextStyle.body
                      .of(context)
                      .copyWith(color: context.colorScheme.onSurfaceVariant),
                ),
              ),
      ),
    );
  }
}
