import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/divider.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/focus.dart';
import 'package:prism_ui/inherited.dart';
import 'package:prism_ui/item_position.dart';
import 'package:prism_ui/measure.dart';
import 'package:prism_ui/metrics.dart';
import 'package:prism_ui/models.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/typography.dart';

import 'button.dart';
import 'card.dart';
import 'list_row.dart';
import 'navigation_dock.dart';
import 'scaffold.dart';

part 'list_row_separator.dart';
part 'list_selected.dart';

/// A section's title, as tall as its action buttons with or without them.
class ListHeader extends StatelessWidget {
  static const _actionSize = TonalButtonSize.section;
  static const _actionsGap = 6.0;

  final String title;
  final List<IconButtonData> actions;

  const ListHeader({super.key, required this.title, this.actions = const []});

  Widget _buildActions() {
    final grouped = actions.length > 1 ? actions.take(2) : null;
    return TonalButtonTheme(
      size: _actionSize,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: appBarActionSpace,
        children: [
          if (grouped != null)
            TonalButtonGroup(
              size: _actionSize,
              children: [
                for (final data in grouped) AppBarActionButton(data: data),
              ],
            ),
          for (final data in actions.skip(grouped?.length ?? 0))
            ElasticPress(
              enabled: data.onPressed != null,
              child: AppBarActionButton(data: data),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final padding = listHeaderPaddingOf(context);
    final lineHeight = MeasureScope.of(
      context,
    ).textHeight(AppTextStyle.headline);
    final overhang = (_actionSize.button - lineHeight) / 2;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        padding.left,
        math.max(0, padding.top - overhang),
        padding.right,
        math.max(_actionsGap, padding.bottom - overhang),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: _actionSize.button),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.headline
                    .of(context)
                    .copyWith(color: context.colorScheme.onSurfaceVariant),
              ),
            ),
            ?null,
            if (actions.isNotEmpty) _buildActions(),
          ],
        ),
      ),
    );
  }
}

class ListFooter extends StatelessWidget {
  final String text;

  const ListFooter({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerLeft,
      padding:
          const EdgeInsets.only(left: 16, right: 16, top: 8) * 1.mAp(context),
      child: Text(text, style: context.listCaptionStyle),
    );
  }
}

class ListSectionGap extends StatelessWidget {
  const ListSectionGap({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: listHeaderPaddingOf(context).top);
  }
}

/// The soft lift a grouped list shares with the dashboard cards, so a
/// settings group and a "today" card sit at the same height on the page.
List<BoxShadow> listGroupShadows(BuildContext context) =>
    context.colorScheme.brightness == Brightness.dark
    ? _listGroupShadowsDark
    : _listGroupShadowsLight;

BoxShadow _groupShadow(
  int alpha,
  double y,
  double cssBlur, [
  double spread = 0,
]) => BoxShadow(
  color: Color.fromARGB(alpha, 0, 0, 0),
  offset: Offset(0, y),
  blurRadius: cssBlur <= 1 ? 0 : (cssBlur / 2 - 0.5) / 0.57735,
  spreadRadius: spread,
);

final _listGroupShadowsLight = [
  _groupShadow(0x0D, 0.5, 1),
  _groupShadow(0x0A, 2, 6),
  _groupShadow(0x17, 12, 32, -6),
];

final _listGroupShadowsDark = [
  _groupShadow(0x80, 1, 2),
  _groupShadow(0x8C, 10, 28, -6),
];

ShapeDecoration listGroupDecoration(BuildContext context) => ShapeDecoration(
  shape: AppShape.of(listItemRadiusOf(ItemPosition.startAndEnd)),
  shadows: listGroupShadows(context),
);

/// A section's rows alone, for a group under a header its caller lays out.
Widget generateGroup(Iterable<Widget> items) {
  return Builder(
    // The group swells under a press and springs back, as a popup menu's card
    // does: the same ElasticPress, pulled only past the card's edges.
    builder: (context) => ElasticPress(
      pullPastEdges: true,
      child: DecoratedBox(
        decoration: listGroupDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...items.mapIndexed<Widget>(
              (index, item) => ItemPositionProvider(
                position: ItemPosition.get(index, items.length),
                child: item,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget generateSection({
  String? title,
  required Iterable<Widget> items,
  List<IconButtonData> actions = const [],
  String? footer,
}) {
  return Column(
    children: [
      if (items.isNotEmpty)
        title != null
            ? ListHeader(title: title, actions: actions)
            : const ListSectionGap(),
      generateGroup(items),
      if (items.isNotEmpty && footer != null) ListFooter(text: footer),
    ],
  );
}
