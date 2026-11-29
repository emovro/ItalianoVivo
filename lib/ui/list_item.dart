import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

sealed class _ListItemAction {
  const _ListItemAction();
}

final class _DefaultAction extends _ListItemAction {
  const _DefaultAction();
}

final class _CheckboxAction extends _ListItemAction {
  const _CheckboxAction({required this.value, this.onChanged});

  final bool value;
  final ValueChanged<bool?>? onChanged;
}

final class _OpenAction extends _ListItemAction {
  const _OpenAction(this.widget);

  final Widget widget;
}

final class _OptionsAction<T> extends _ListItemAction {
  const _OptionsAction({
    required this.options,
    required this.textBuilder,
    required this.value,
    required this.onChanged,
  });

  final List<T> options;
  final T value;
  final String Function(T value) textBuilder;
  final ValueChanged<T> onChanged;
}

final class _InputAction extends _ListItemAction {
  const _InputAction({
    required this.title,
    required this.value,
    required this.onChanged,
    this.maxLength,
    this.keyboardType,
  });

  final String title;
  final String value;

  /// Told what was entered; not told when the dialog is cancelled.
  final ValueChanged<String> onChanged;
  final int? maxLength;
  final TextInputType? keyboardType;
}

/// A settings row: plain, opening a page, picking one of [options], editing a
/// value in a dialog, or ticking a box.
class ListItem<T> extends StatelessWidget {
  static const _padding = EdgeInsets.symmetric(horizontal: 16);

  // A value button or a checkbox at the end brings its own room.
  static const _controlPadding = EdgeInsets.only(left: 16, right: 8);

  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final EdgeInsets padding;
  final double? horizontalTitleGap;
  final Widget? trailing;
  final _ListItemAction _action;
  final void Function()? onTap;

  const ListItem({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
  }) : padding = _padding,
       horizontalTitleGap = null,
       _action = const _DefaultAction();

  ListItem.open({
    super.key,
    required this.title,
    this.leading,
    required Widget widget,
  }) : subtitle = null,
       padding = _padding,
       horizontalTitleGap = null,
       trailing = null,
       _action = _OpenAction(widget),
       onTap = null;

  ListItem.options({
    super.key,
    required this.title,
    this.leading,
    required List<T> options,
    required T value,
    required String Function(T value) textBuilder,
    required ValueChanged<T> onChanged,
  }) : subtitle = null,
       padding = _controlPadding,
       horizontalTitleGap = null,
       _action = _OptionsAction<T>(
         options: options,
         value: value,
         textBuilder: textBuilder,
         onChanged: onChanged,
       ),
       trailing = null,
       onTap = null;

  ListItem.input({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    required String dialogTitle,
    required String value,
    required ValueChanged<String> onChanged,
    int? maxLength,
    TextInputType? keyboardType,
  }) : padding = _padding,
       horizontalTitleGap = null,
       _action = _InputAction(
         title: dialogTitle,
         value: value,
         onChanged: onChanged,
         maxLength: maxLength,
         keyboardType: keyboardType,
       ),
       onTap = null;

  ListItem.checkbox({
    super.key,
    required this.title,
    this.subtitle,
    bool value = false,
    ValueChanged<bool?>? onChanged,
  }) : leading = null,
       padding = _controlPadding,
       horizontalTitleGap = 8,
       _action = _CheckboxAction(value: value, onChanged: onChanged),
       trailing = null,
       onTap = null;

  Widget _buildRow({
    required ItemPosition? position,
    void Function()? onTap,
    Widget? trailing,
  }) {
    if (position != null) {
      // OpenContainer reparents the closed tile out of the section's provider.
      return ItemPositionProvider(
        position: position,
        child: DecorationListItem(
          leading: leading,
          title: title,
          subtitle: subtitle,
          trailing: trailing ?? this.trailing,
          contentPadding: padding,
          horizontalTitleGap: horizontalTitleGap,
          onPressed: onTap,
        ),
      );
    }
    final row = ListRow(
      leading: leading,
      title: title,
      subtitle: subtitle,
      trailing: trailing ?? this.trailing,
      padding: padding,
      horizontalTitleGap: horizontalTitleGap,
    );
    if (onTap == null) {
      return row;
    }
    return PressSurface(
      fill: Colors.transparent,
      shape: AppShape.all(AppCorner.none),
      onPressed: onTap,
      child: row,
    );
  }

  @override
  Widget build(BuildContext context) {
    final position = ItemPositionProvider.of(context)?.position;
    switch (_action) {
      case _OpenAction(:final widget):
        return _buildRow(
          position: position,
          trailing: const GlyphIcon(Glyphs.chevronForward),
          // On a phone the page floats as a card that springs out of this
          // row; wider, it comes as a sheet's page.
          onTap: () => BaseNavigator.push<void>(
            context,
            context.isMobileView
                ? widget
                : SheetProvider(type: SheetType.page, child: widget),
          ),
        );
      case final _OptionsAction options:
        final optionsDelegate = options as _OptionsAction<T>;
        PopupOpen? openMenu;
        return _buildRow(
          position: position,
          // As an iOS pop-up row does, a tap anywhere on the row opens the
          // menu out of its value.
          onTap: () => openMenu?.call(),
          trailing: PopupAnchor(
            targetBuilder: (open) {
              openMenu = open;
              return _OptionsValueButton(
                label: optionsDelegate.textBuilder(optionsDelegate.value),
                onPressed: open,
              );
            },
            popupBuilder: (_) => PopupMenu(
              items: [
                for (final option in optionsDelegate.options)
                  PopupMenuItem(
                    label: optionsDelegate.textBuilder(option),
                    checked: option == optionsDelegate.value,
                    onPressed: () => optionsDelegate.onChanged(option),
                  ),
              ],
            ),
          ),
        );
      case final _InputAction inputDelegate:
        return _buildRow(
          position: position,
          onTap: () async {
            final value = await showFloatingDialog<String>(
              context: Navigator.of(context, rootNavigator: true).context,
              child: InputDialog(
                title: inputDelegate.title,
                value: inputDelegate.value,
                inputFormatters: inputDelegate.maxLength == null
                    ? null
                    : [
                        LengthLimitingTextInputFormatter(
                          inputDelegate.maxLength,
                        ),
                      ],
                keyboardType: inputDelegate.keyboardType,
              ),
            );
            if (value != null && context.mounted) {
              inputDelegate.onChanged(value);
            }
          },
        );
      case final _CheckboxAction checkboxDelegate:
        return _buildRow(
          position: position,
          onTap: checkboxDelegate.onChanged == null
              ? null
              : () {
                  checkboxDelegate.onChanged!(!checkboxDelegate.value);
                },
          trailing: Checkbox(
            value: checkboxDelegate.value,
            onChanged: checkboxDelegate.onChanged,
          ),
        );
      case _DefaultAction():
        return _buildRow(position: position, onTap: onTap);
    }
  }
}

const _optionsValueMaxWidth = 160.0;

class _OptionsValueButton extends StatelessWidget {
  const _OptionsValueButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: ButtonStyle.from(
        foregroundColor: context.colorScheme.onSurfaceVariant,
        textStyle: context.listTitleStyle,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _optionsValueMaxWidth),
            child: PopupValueText(label),
          ),
          const GlyphIcon(Glyphs.picker),
        ],
      ),
    );
  }
}
