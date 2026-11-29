import 'package:flutter/widgets.dart';
import 'package:prism_ui/text_field.dart';

/// Text on its own that can be selected, without a [SelectionArea] around it.
class SelectableText extends StatefulWidget {
  const SelectableText(String this.data, {super.key, this.style})
    : textSpan = null;

  const SelectableText.rich(TextSpan this.textSpan, {super.key, this.style})
    : data = null;

  final String? data;
  final TextSpan? textSpan;
  final TextStyle? style;

  @override
  State<SelectableText> createState() => _SelectableTextState();
}

class _SelectableTextState extends State<SelectableText> {
  late final _controller = _SpanController(_span);
  final _focusNode = FocusNode(skipTraversal: true);

  TextSpan get _span => widget.textSpan ?? TextSpan(text: widget.data ?? '');

  @override
  void didUpdateWidget(SelectableText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data ||
        widget.textSpan != oldWidget.textSpan) {
      _controller.span = _span;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SelectableField(
      controller: _controller,
      focusNode: _focusNode,
      style: DefaultTextStyle.of(context).style.merge(widget.style),
    );
  }
}

// Its own type, so that finding the TextFields means the ones that take input.
class _SelectableField extends TextField {
  const _SelectableField({super.controller, super.focusNode, super.style})
    : super(
        decoration: null,
        readOnly: true,
        showCursor: false,
        autocorrect: false,
        maxLines: null,
        scrollPhysics: const NeverScrollableScrollPhysics(),
        mouseCursor: SystemMouseCursors.text,
      );
}

class _SpanController extends TextEditingController {
  _SpanController(this._span) : super(text: _span.toPlainText());

  TextSpan _span;

  set span(TextSpan value) {
    _span = value;
    final text = value.toPlainText();
    this.value = TextEditingValue(
      text: text,
      selection: text == this.text
          ? selection
          : const TextSelection.collapsed(offset: -1),
    );
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) => TextSpan(style: style, children: [_span]);
}
