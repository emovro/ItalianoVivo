import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/button.dart';
import 'package:prism_ui/common_button.dart';
import 'package:prism_ui/focus.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/l10n.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/surface.dart';
import 'package:prism_ui/text_field.dart';
import 'package:prism_ui/theme_data.dart';
import 'package:prism_ui/typography.dart';

const _maxLength = 256;

// As iOS 27 sets its field: the glyph's center 22 dp in, the clear button's 24.5.
const double _glyphInset = 12;
const double _textInset = 41;
const double _clearReach = 49;
const double _clearSize = 24;

/// A search field as iOS 27 draws one, on [fill] or on what stands behind it.
class SearchField extends StatefulWidget {
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool autofocus;

  const SearchField({
    super.key,
    this.onChanged,
    this.controller,
    this.focusNode,
    this.autofocus = false,
  });

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  TextEditingController? _ownedController;

  TextEditingController get _controller =>
      widget.controller ?? (_ownedController ??= TextEditingController());

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  void _handleClear() {
    _controller.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final localizations = UiLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final pill = AppShape.input.copyWith(borderRadius: AppRadius.full);
    return ListenableBuilder(
      listenable: Listenable.merge([_controller, FocusMovedByKey.instance]),
      builder: (_, _) {
        final empty = _controller.text.isEmpty;
        final ringed = FocusMovedByKey.instance.value;
        return TextField(
          controller: _controller,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          textAlignVertical: TextAlignVertical.center,
          textInputAction: TextInputAction.search,
          style: AppTextStyle.body.of(context),
          inputFormatters: [LengthLimitingTextInputFormatter(_maxLength)],
          onChanged: widget.onChanged,
          // Not dense: a dense decorator fits its fill to the text and ignores
          // the minimum height, which desktop's compact density left short.
          decoration: InputDecoration(
            constraints: BoxConstraints.tightFor(
              height: TonalButtonSize.bar.button,
            ),
            filled: false,
            hintText: localizations.search,
            border: pill.copyWith(borderSide: BorderSide.none),
            enabledBorder: pill.copyWith(borderSide: BorderSide.none),
            focusedBorder: pill.copyWith(
              borderSide: ringed ? focusRingSide(colorScheme) : BorderSide.none,
            ),
            contentPadding: EdgeInsetsDirectional.only(end: empty ? 12 : 0),
            prefixIcon: const Padding(
              padding: EdgeInsetsDirectional.only(start: _glyphInset),
              child: GlyphIcon(Glyphs.search, size: 20),
            ),
            prefixIconConstraints: const BoxConstraints.tightFor(
              width: _textInset,
            ),
            suffixIcon: empty
                ? null
                : SizedBox(
                    width: _clearReach,
                    child: IconButton(
                      tooltip: localizations.clearSearch,
                      onPressed: _handleClear,
                      style: ButtonStyle.from(
                        foregroundColor: colorScheme.onSurface,
                      ),
                      icon: const GlyphIcon(
                        Glyphs.clearField,
                        size: _clearSize,
                        fill: 1,
                      ),
                    ),
                  ),
            suffixIconConstraints: const BoxConstraints(),
          ),
        );
      },
    );
  }
}
