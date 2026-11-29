import 'dart:math' as math;

import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:juanjuan/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

const _cardPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 18);

class DashboardCard extends StatelessWidget {
  const DashboardCard({
    super.key,
    this.padding,
    this.onTap,
    required this.child,
  });

  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shape = AppShape.all(DashboardCorner.card);
    final content = Padding(padding: padding ?? _cardPadding, child: child);
    final onTap = this.onTap;
    final card = Container(
      clipBehavior: Clip.none,
      decoration: ShapeDecoration(
        color: DashboardColors.of(context).card,
        shape: shape,
        shadows: DashboardShadows.e1(context),
      ),
      child: onTap == null
          ? content
          : PressSurface(
              fill: Colors.transparent,
              shape: shape,
              onPressed: onTap,
              childFills: true,
              child: content,
            ),
    );
    if (onTap != null) {
      // A card that can be pressed swells under the press and springs back, as
      // the other controls do.
      return ElasticPress(child: card);
    }
    return Semantics(container: true, child: card);
  }
}

class DashboardCardHeader extends StatelessWidget {
  const DashboardCardHeader({
    super.key,
    this.glyph,
    this.glyphColor,
    required this.title,
    this.trailing = const [],
    this.chevron = false,
  });

  static const glyphSize = 18.0;

  final Glyph? glyph;

  /// Tints the [glyph]; the secondary text color when null.
  final Color? glyphColor;
  final String title;

  final List<Widget> trailing;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final iconColor = glyphColor ?? colorScheme.onSurfaceVariant;
    final end = [
      ...trailing,
      if (chevron)
        GlyphIcon(
          AppGlyphs.chevronForward,
          size: 18,
          color: colorScheme.onSurfaceVariant,
        ),
    ];
    final start = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: DashboardText.cardTitle(context),
    );
    // A least height, not a fixed one: large system text grows the header
    // rather than being cut off.
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 26),
      child: Row(
        spacing: 8,
        children: [
          if (glyph case final glyph?)
            GlyphIcon(glyph, size: glyphSize, color: iconColor),
          Expanded(
            child: end.isEmpty
                ? start
                : DashboardCappedRow(
                    start: start,
                    end: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: end,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Lays [end] out first at its own width, up to [share] of the row and scaled
/// down past that, so long translations or large text never overflow; [start]
/// takes what is left.
class DashboardCappedRow extends StatelessWidget {
  const DashboardCappedRow({super.key, required this.start, required this.end});

  final Widget start;
  final Widget end;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        spacing: 8,
        children: [
          Expanded(child: start),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(0, constraints.maxWidth - 8) * 0.5,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: SizedBox(
                height: constraints.hasBoundedHeight
                    ? constraints.maxHeight
                    : null,
                child: end,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A few words or a count at the end of a card's header: the words alone, so
/// they read as a note on the card, where a pill read as a button.
class DashboardLabel extends StatelessWidget {
  const DashboardLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      style: AppTextStyle.footnote
          .of(context)
          .toTabular
          .copyWith(color: context.colorScheme.onSurfaceVariant),
    );
  }
}

/// A small neutral pill with one of a word's tags, among the others.
class DashboardChip extends StatelessWidget {
  const DashboardChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    // The row hugs the label, so the pill is only as wide as its words and
    // the label sits in the middle of its height.
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: ShapeDecoration(
        color: DashboardColors.of(context).tone,
        shape: AppShape.full,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .toTabular
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// A block inside a card, one tone off the card itself.
class DashboardBlock extends StatelessWidget {
  const DashboardBlock({
    super.key,
    required this.radius,
    this.color,
    this.padding = EdgeInsets.zero,
    this.onTap,
    required this.child,
  });

  final double radius;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shape = AppShape.all(radius);
    final content = Padding(padding: padding, child: child);
    final fill = color ?? DashboardColors.of(context).tone;
    final onTap = this.onTap;
    if (onTap == null) {
      return DecoratedBox(
        decoration: ShapeDecoration(color: fill, shape: shape),
        child: content,
      );
    }
    return PressSurface(
      fill: fill,
      shape: shape,
      onPressed: onTap,
      childFills: true,
      child: content,
    );
  }
}
