import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';

enum PillButtonStyle { primary, neutral }

/// A glass pill with the same selected tint and elastic press as the bottom
/// tab bar, used for every labeled action in the Italian pages.
class PillButton extends StatefulWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.glyph,
    this.style = PillButtonStyle.primary,
    this.expanded = false,
    this.strongFeedback = false,
    this.dense = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Glyph? glyph;
  final PillButtonStyle style;
  final bool expanded;

  /// Answers a press with the firmer beat of a decision taken, not the light
  /// one of an ordinary press.
  final bool strongFeedback;

  /// Less room beside the label and a smaller gap to the glyph, with the label
  /// shrinking to the width it is given, so that four of them fit in a row.
  /// What a row of four gives up in width it takes in height: these are taller
  /// than a pill that stands alone.
  final bool dense;

  @override
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  // Moves the pill as a page it opened returns into it; see
  // [PressOrigin.record]. Left undisposed, as the page may outlive it.
  final _lift = ValueNotifier<Offset>(Offset.zero);

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final press = widget.onPressed;
    final enabled = press != null;
    final primary = widget.style == PillButtonStyle.primary;
    final foreground = enabled
        ? primary
              ? colorScheme.primary
              : colorScheme.onSurface
        : colorScheme.onSurface.withValues(alpha: 0.38);
    final fill = primary
        ? colorScheme.primary.withValues(alpha: enabled ? 0.16 : 0.07)
        : colorScheme.onSurface.withValues(alpha: 0.06);
    final label = AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: Text(
        widget.label,
        key: ValueKey(widget.label),
        style: AppTextStyle.subheadline
            .of(context)
            .copyWith(color: foreground, fontWeight: FontWeight.w600),
      ),
    );
    final content = Padding(
      // 44 dp tall at the least, the touch target a pill must give a finger.
      padding: EdgeInsets.symmetric(
        horizontal: widget.dense ? 8 : 16,
        vertical: widget.dense ? 13 : 12,
      ),
      child: Row(
        mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.glyph case final glyph?) ...[
            GlyphIcon(glyph, size: 18, color: foreground),
            SizedBox(width: widget.dense ? 5 : 7),
          ],
          if (widget.dense)
            Flexible(
              child: FittedBox(fit: BoxFit.scaleDown, child: label),
            )
          else
            label,
        ],
      ),
    );
    final body = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: ShapeDecoration(color: fill, shape: AppShape.full),
      child: content,
    );
    // Without glass the pill floats on the dock's own shadow, which reaches
    // past its box; a popup opening out of it takes that in its snapshot of
    // the pill (PopupAnchor).
    final surface = LiquidGlassScope.of(context)
        ? LiquidGlass(style: LiquidGlassStyle.pill(colorScheme), child: body)
        : DecoratedBox(
            decoration: ShapeDecoration(
              shape: AppShape.full,
              shadows: dockShadows(colorScheme),
            ),
            child: body,
          );
    return ElasticPress(
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // The page this opens springs out of the pill itself, and back into
        // it, which rises past its place and settles as the page lands.
        onTap: press == null
            ? null
            : () {
                if (widget.strongFeedback) {
                  Haptics.confirm();
                } else {
                  Haptics.tap();
                }
                PressOrigin.record(context, lift: _lift, tint: fill);
                press();
              },
        child: ValueListenableBuilder<Offset>(
          valueListenable: _lift,
          builder: (_, lift, child) =>
              Transform.translate(offset: lift, child: child),
          child: surface,
        ),
      ),
    );
  }
}
