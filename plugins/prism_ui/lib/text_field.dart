import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/input_border.dart';
import 'package:prism_ui/navigation_dock.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/text_loupe.dart';
import 'package:prism_ui/text_selection_controls.dart';
import 'package:prism_ui/text_selection_menu.dart';
import 'package:prism_ui/theme_data.dart';
import 'package:prism_ui/typography.dart';

export 'package:prism_ui/input_border.dart';

const _minFieldHeight = 48.0;
const _inputGap = 4.0;
const _iconToInputGap = 4.0;
const _borderDuration = Duration(milliseconds: 167);
const _hintFade = Duration(milliseconds: 20);

/// What a field shows around its text. No field here reports an error or
/// counts its characters, so there are no lines under it.
class InputDecoration {
  const InputDecoration({
    this.hint,
    this.hintText,
    this.hintStyle,
    this.hintMaxLines,
    this.prefixText,
    this.prefixIcon,
    this.suffixIcon,
    this.prefixIconConstraints,
    this.suffixIconConstraints,
    this.constraints,
    this.contentPadding,
    this.isCollapsed,
    this.filled,
    this.fillColor,
    this.hoverColor,
    this.border,
    this.enabledBorder,
    this.disabledBorder,
    this.focusedBorder,
    this.enabled = true,
  });

  const InputDecoration.collapsed({this.hintText, this.hint, this.hintStyle})
    : hintMaxLines = null,
      prefixText = null,
      prefixIcon = null,
      suffixIcon = null,
      prefixIconConstraints = null,
      suffixIconConstraints = null,
      constraints = null,
      contentPadding = EdgeInsets.zero,
      isCollapsed = true,
      filled = null,
      fillColor = null,
      hoverColor = null,
      border = const NoInputBorder(),
      enabledBorder = null,
      disabledBorder = null,
      focusedBorder = null,
      enabled = true;

  final Widget? hint;
  final String? hintText;
  final TextStyle? hintStyle;
  final int? hintMaxLines;
  final String? prefixText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final BoxConstraints? prefixIconConstraints;
  final BoxConstraints? suffixIconConstraints;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry? contentPadding;
  final bool? isCollapsed;
  final bool? filled;
  final Color? fillColor;
  final Color? hoverColor;
  final InputBorder? border;
  final InputBorder? enabledBorder;
  final InputBorder? disabledBorder;
  final InputBorder? focusedBorder;
  final bool enabled;

  InputDecoration copyWith({
    int? hintMaxLines,
    EdgeInsetsGeometry? contentPadding,
    bool? filled,
    Color? fillColor,
    Color? hoverColor,
    InputBorder? border,
    InputBorder? enabledBorder,
    InputBorder? disabledBorder,
    InputBorder? focusedBorder,
    bool? enabled,
  }) {
    return InputDecoration(
      hint: hint,
      hintText: hintText,
      hintStyle: hintStyle,
      hintMaxLines: hintMaxLines ?? this.hintMaxLines,
      prefixText: prefixText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      prefixIconConstraints: prefixIconConstraints,
      suffixIconConstraints: suffixIconConstraints,
      constraints: constraints,
      contentPadding: contentPadding ?? this.contentPadding,
      isCollapsed: isCollapsed,
      filled: filled ?? this.filled,
      fillColor: fillColor ?? this.fillColor,
      hoverColor: hoverColor ?? this.hoverColor,
      border: border ?? this.border,
      enabledBorder: enabledBorder ?? this.enabledBorder,
      disabledBorder: disabledBorder ?? this.disabledBorder,
      focusedBorder: focusedBorder ?? this.focusedBorder,
      enabled: enabled ?? this.enabled,
    );
  }

  InputDecoration applyDefaults(InputDecorationThemeData theme) {
    return copyWith(
      contentPadding: contentPadding ?? theme.contentPadding,
      filled: filled ?? theme.filled,
      fillColor: fillColor ?? theme.fillColor,
      hoverColor: hoverColor ?? theme.hoverColor,
      border: border ?? theme.border,
      enabledBorder: enabledBorder ?? theme.enabledBorder,
      disabledBorder: disabledBorder ?? theme.disabledBorder,
      focusedBorder: focusedBorder ?? theme.focusedBorder,
    );
  }
}

class InputDecorationThemeData {
  const InputDecorationThemeData({
    this.contentPadding,
    this.filled = false,
    this.fillColor,
    this.hoverColor,
    this.border = AppShape.input,
    this.enabledBorder,
    this.disabledBorder,
    this.focusedBorder,
  });

  final EdgeInsetsGeometry? contentPadding;
  final bool filled;
  final Color? fillColor;
  final Color? hoverColor;
  final InputBorder? border;
  final InputBorder? enabledBorder;
  final InputBorder? disabledBorder;
  final InputBorder? focusedBorder;

  InputDecorationThemeData copyWith({
    EdgeInsetsGeometry? contentPadding,
    bool? filled,
    Color? fillColor,
    Color? hoverColor,
    InputBorder? border,
    InputBorder? enabledBorder,
    InputBorder? disabledBorder,
    InputBorder? focusedBorder,
  }) {
    return InputDecorationThemeData(
      contentPadding: contentPadding ?? this.contentPadding,
      filled: filled ?? this.filled,
      fillColor: fillColor ?? this.fillColor,
      hoverColor: hoverColor ?? this.hoverColor,
      border: border ?? this.border,
      enabledBorder: enabledBorder ?? this.enabledBorder,
      disabledBorder: disabledBorder ?? this.disabledBorder,
      focusedBorder: focusedBorder ?? this.focusedBorder,
    );
  }
}

class InputDecorationTheme extends InheritedWidget {
  const InputDecorationTheme({
    super.key,
    required this.data,
    required super.child,
  });

  final InputDecorationThemeData data;

  static InputDecorationThemeData of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<InputDecorationTheme>()
          ?.data ??
      const InputDecorationThemeData();

  @override
  bool updateShouldNotify(InputDecorationTheme oldWidget) =>
      oldWidget.data != data;
}

/// Lays a field out inside its fill, border and icons.
class InputDecorator extends StatelessWidget {
  const InputDecorator({
    super.key,
    required this.decoration,
    this.baseStyle,
    this.textAlign,
    this.textAlignVertical,
    this.isFocused = false,
    this.isHovering = false,
    this.isEmpty = false,
    this.child,
  });

  final InputDecoration decoration;
  final TextStyle? baseStyle;
  final TextAlign? textAlign;
  final TextAlignVertical? textAlignVertical;
  final bool isFocused;
  final bool isHovering;
  final bool isEmpty;
  final Widget? child;

  InputBorder _border(BuildContext context, InputDecoration decoration) {
    final specific = !decoration.enabled
        ? decoration.disabledBorder
        : isFocused
        ? decoration.focusedBorder
        : decoration.enabledBorder;
    if (specific != null) {
      return specific;
    }
    final border = decoration.border ?? AppShape.input;
    if (border.borderSide == BorderSide.none) {
      return border;
    }
    final colorScheme = context.colorScheme;
    final focused = isFocused && decoration.enabled;
    final color = !decoration.enabled
        ? colorScheme.onSurface.withValues(
            alpha: decoration.filled == true ? 0.38 : 0.12,
          )
        : focused
        ? colorScheme.primary
        : isHovering
        ? colorScheme.onSurface
        : decoration.filled == true
        ? colorScheme.onSurfaceVariant
        : colorScheme.outline;
    return border.copyWith(
      borderSide: BorderSide(color: color, width: focused ? 2 : 1),
    );
  }

  Color _iconColor(BuildContext context, InputDecoration decoration) {
    final colorScheme = context.colorScheme;
    return !decoration.enabled
        ? colorScheme.onSurface.withValues(alpha: 0.38)
        : colorScheme.onSurfaceVariant;
  }

  Widget _icon(
    BuildContext context,
    Widget icon,
    BoxConstraints? constraints,
    Color color,
  ) {
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        child: ConstrainedBox(
          constraints:
              constraints ??
              Theme.of(context).visualDensity.effectiveConstraints(
                const BoxConstraints(
                  minWidth: _minFieldHeight,
                  minHeight: _minFieldHeight,
                ),
              ),
          child: IconTheme.merge(
            data: IconThemeData(color: color, size: 24),
            child: Semantics(child: icon),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final decoration = this.decoration.applyDefaults(
      InputDecorationTheme.of(context),
    );
    final colorScheme = context.colorScheme;
    final direction = Directionality.of(context);
    final collapsed = decoration.isCollapsed == true;
    final filled = decoration.filled == true;
    final border = _border(context, decoration);
    final hasGap = !collapsed && (border.isOutline || filled);
    final inputGap = hasGap ? _inputGap : 0.0;
    final padding =
        (decoration.contentPadding ??
                _defaultPadding(
                  collapsed: collapsed,
                  outline: border.isOutline,
                  filled: filled,
                ))
            .resolve(direction);
    final density = collapsed
        ? 0.0
        : Theme.of(context).visualDensity.baseSizeAdjustment.dy;
    final align =
        textAlignVertical ??
        (border.isOutline ? TextAlignVertical.center : TextAlignVertical.top);
    final vertical = padding.top + padding.bottom + density;
    final top = align.y == 0 ? vertical / 2 : padding.top + density / 2;
    final bottom = align.y == 0 ? vertical / 2 : padding.bottom + density / 2;

    final input = _input(context, decoration);
    final prefixIcon = decoration.prefixIcon;
    final suffixIcon = decoration.suffixIcon;
    final iconColor = _iconColor(context, decoration);
    final field = _Container(
      border: border,
      fill: filled
          ? decoration.fillColor ?? colorScheme.surfaceContainerHighest
          : null,
      hover: filled && isHovering && decoration.enabled
          ? decoration.hoverColor ??
                colorScheme.onSurface.withValues(alpha: 0.08)
          : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: collapsed ? 0 : _minFieldHeight),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (prefixIcon != null)
              _icon(
                context,
                prefixIcon,
                decoration.prefixIconConstraints,
                iconColor,
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: prefixIcon != null
                      ? _iconToInputGap
                      : (direction == TextDirection.ltr
                                ? padding.left
                                : padding.right) +
                            inputGap,
                  end: suffixIcon != null
                      ? _iconToInputGap
                      : (direction == TextDirection.ltr
                                ? padding.right
                                : padding.left) +
                            inputGap,
                  top: top < 0 ? 0 : top,
                  bottom: bottom < 0 ? 0 : bottom,
                ),
                child: input,
              ),
            ),
            if (suffixIcon != null)
              _icon(
                context,
                suffixIcon,
                decoration.suffixIconConstraints,
                iconColor,
              ),
          ],
        ),
      ),
    );
    final constraints = decoration.constraints;
    return constraints == null
        ? field
        : ConstrainedBox(constraints: constraints, child: field);
  }

  Widget _input(BuildContext context, InputDecoration decoration) {
    final colorScheme = context.colorScheme;
    final style = AppTextStyle.body.of(context).merge(baseStyle);
    final variant = style.copyWith(
      color: decoration.enabled
          ? colorScheme.onSurfaceVariant
          : colorScheme.onSurface.withValues(alpha: 0.38),
    );
    final hintWidget =
        decoration.hint ??
        (decoration.hintText == null
            ? null
            : Text(
                decoration.hintText!,
                style: variant.merge(decoration.hintStyle),
                textAlign: textAlign,
                maxLines: decoration.hintMaxLines,
                overflow: TextOverflow.ellipsis,
              ));
    final content = hintWidget == null
        ? child ?? const SizedBox.shrink()
        : Stack(
            fit: StackFit.passthrough,
            children: [
              IgnorePointer(
                child: AnimatedOpacity(
                  opacity: isEmpty ? 1 : 0,
                  duration: _hintFade,
                  child: hintWidget,
                ),
              ),
              ?child,
            ],
          );
    final prefixText = decoration.prefixText;
    if (prefixText == null) {
      return content;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        AnimatedOpacity(
          opacity: isEmpty ? 0 : 1,
          duration: _borderDuration,
          curve: Curves.fastOutSlowIn,
          child: Text(prefixText, style: variant),
        ),
        Expanded(child: content),
      ],
    );
  }

  static EdgeInsetsGeometry _defaultPadding({
    required bool collapsed,
    required bool outline,
    required bool filled,
  }) {
    if (collapsed) {
      return EdgeInsetsDirectional.zero;
    }
    if (outline) {
      return const EdgeInsetsDirectional.fromSTEB(12, 20, 12, 12);
    }
    return EdgeInsetsDirectional.symmetric(
      horizontal: filled ? 12 : 0,
      vertical: 8,
    );
  }
}

class _BorderTween extends Tween<ShapeBorder?> {
  _BorderTween({super.end});

  @override
  ShapeBorder? lerp(double t) => ShapeBorder.lerp(begin, end, t);
}

class _Container extends StatelessWidget {
  const _Container({
    required this.border,
    required this.fill,
    required this.hover,
    required this.child,
  });

  final InputBorder border;
  final Color? fill;
  final Color? hover;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<ShapeBorder?>(
      tween: _BorderTween(end: border),
      duration: context.motionDuration(_borderDuration),
      curve: Curves.fastOutSlowIn,
      builder: (context, value, child) => CustomPaint(
        painter: _ContainerPainter(
          border: value ?? border,
          fill: fill,
          hover: hover,
          textDirection: Directionality.of(context),
        ),
        child: child,
      ),
      child: child,
    );
  }
}

class _ContainerPainter extends CustomPainter {
  const _ContainerPainter({
    required this.border,
    required this.fill,
    required this.hover,
    required this.textDirection,
  });

  final ShapeBorder border;
  final Color? fill;
  final Color? hover;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final fill = this.fill;
    if (fill != null) {
      final color = hover == null ? fill : Color.alphaBlend(hover!, fill);
      border.paintInterior(
        canvas,
        rect,
        Paint()..color = color,
        textDirection: textDirection,
      );
    }
    border.paint(canvas, rect, textDirection: textDirection);
  }

  @override
  bool shouldRepaint(_ContainerPainter oldDelegate) =>
      oldDelegate.border != border ||
      oldDelegate.fill != fill ||
      oldDelegate.hover != hover ||
      oldDelegate.textDirection != textDirection;
}

class _SelectionGestures extends TextSelectionGestureDetectorBuilder {
  _SelectionGestures(this._state) : super(delegate: _state);

  final _TextFieldState _state;

  // The press would keep moving the field and its glass under the loupe.
  @override
  void onSingleLongTapStart(LongPressStartDetails details) {
    super.onSingleLongTapStart(details);
    ElasticPress.maybeOf(_state.context)?.release();
  }
}

class TextField extends StatefulWidget {
  const TextField({
    super.key,
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.style,
    this.textAlign = TextAlign.start,
    this.textAlignVertical,
    this.readOnly = false,
    this.showCursor,
    this.autofocus = false,
    this.autocorrect = true,
    this.maxLines = 1,
    this.minLines,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.enabled,
    this.cursorWidth = 2,
    this.mouseCursor,
    this.scrollPhysics,
    this.autofillHints = const <String>[],
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final InputDecoration? decoration;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final TextStyle? style;
  final TextAlign textAlign;
  final TextAlignVertical? textAlignVertical;
  final bool readOnly;
  final bool? showCursor;
  final bool autofocus;
  final bool autocorrect;
  final int? maxLines;
  final int? minLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final bool? enabled;
  final double cursorWidth;
  final MouseCursor? mouseCursor;
  final ScrollPhysics? scrollPhysics;
  final Iterable<String>? autofillHints;

  @override
  State<TextField> createState() => _TextFieldState();
}

class _TextFieldState extends State<TextField>
    implements TextSelectionGestureDetectorBuilderDelegate, AutofillClient {
  TextEditingController? _controller;
  FocusNode? _focusNode;
  late final _gestures = _SelectionGestures(this);
  // EditableText drops its selection overlay, and the loupe in it, whenever this
  // changes identity.
  late final _loupeConfiguration = TextMagnifierConfiguration(
    magnifierBuilder: (context, controller, info) =>
        Theme.of(context).visualPlatform == TargetPlatform.android &&
            _effectiveController.text.isEmpty
        ? null
        : textLoupeConfiguration.magnifierBuilder(context, controller, info),
  );
  bool _isHovering = false;
  bool _showSelectionHandles = false;

  TextEditingController get _effectiveController =>
      widget.controller ?? _controller!;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_focusNode ??= FocusNode());

  @override
  late bool forcePressEnabled;

  @override
  final GlobalKey<EditableTextState> editableTextKey =
      GlobalKey<EditableTextState>();

  @override
  bool get selectionEnabled => _isEnabled;

  bool get _isEnabled => widget.enabled ?? widget.decoration?.enabled ?? true;

  int get _currentLength => _effectiveController.value.text.characters.length;

  EditableTextState? get _editableText => editableTextKey.currentState;

  bool get _canRequestFocus =>
      switch (MediaQuery.maybeNavigationModeOf(context) ??
      NavigationMode.traditional) {
        NavigationMode.traditional => _isEnabled,
        NavigationMode.directional => true,
      };

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _controller = TextEditingController();
    }
    _effectiveFocusNode.canRequestFocus = _isEnabled;
    _effectiveFocusNode.addListener(_handleFocusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _effectiveFocusNode.canRequestFocus = _canRequestFocus;
  }

  @override
  void didUpdateWidget(TextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == null && oldWidget.controller != null) {
      _controller = TextEditingController.fromValue(
        oldWidget.controller!.value,
      );
    } else if (widget.controller != null && oldWidget.controller == null) {
      _controller?.dispose();
      _controller = null;
    }
    if (widget.focusNode != oldWidget.focusNode) {
      (oldWidget.focusNode ?? _focusNode)?.removeListener(_handleFocusChanged);
      (widget.focusNode ?? _focusNode)?.addListener(_handleFocusChanged);
    }
    _effectiveFocusNode.canRequestFocus = _canRequestFocus;
    if (_effectiveFocusNode.hasFocus &&
        widget.readOnly != oldWidget.readOnly &&
        _isEnabled &&
        _effectiveController.selection.isCollapsed) {
      _showSelectionHandles = !widget.readOnly;
    }
  }

  @override
  void dispose() {
    _effectiveFocusNode.removeListener(_handleFocusChanged);
    _focusNode?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _handleFocusChanged() => setState(() {});

  bool _shouldShowSelectionHandles(SelectionChangedCause? cause) {
    if (!_gestures.shouldShowSelectionToolbar ||
        !_gestures.shouldShowSelectionHandles ||
        cause == SelectionChangedCause.keyboard ||
        (widget.readOnly && _effectiveController.selection.isCollapsed) ||
        !_isEnabled) {
      return false;
    }
    return cause == SelectionChangedCause.longPress ||
        cause == SelectionChangedCause.stylusHandwriting ||
        _effectiveController.text.isNotEmpty;
  }

  void _handleSelectionChanged(
    TextSelection selection,
    SelectionChangedCause? cause,
  ) {
    final show = _shouldShowSelectionHandles(cause);
    if (show != _showSelectionHandles) {
      setState(() => _showSelectionHandles = show);
    }
    if (cause == SelectionChangedCause.longPress) {
      _editableText?.bringIntoView(selection.extent);
    }
    if (cause == SelectionChangedCause.drag && isDesktopPlatform) {
      _editableText?.hideToolbar();
    }
  }

  void _handleSelectionHandleTapped() {
    if (_effectiveController.selection.isCollapsed) {
      _editableText!.toggleToolbar();
    }
  }

  void _handleHover(bool hovering) {
    if (hovering != _isHovering) {
      setState(() => _isHovering = hovering);
    }
  }

  @override
  String get autofillId => _editableText!.autofillId;

  @override
  void autofill(TextEditingValue newEditingValue) =>
      _editableText!.autofill(newEditingValue);

  @override
  TextInputConfiguration get textInputConfiguration {
    final autofillHints = widget.autofillHints?.toList(growable: false);
    return _editableText!.textInputConfiguration.copyWith(
      autofillConfiguration: autofillHints == null
          ? AutofillConfiguration.disabled
          : AutofillConfiguration(
              uniqueIdentifier: autofillId,
              autofillHints: autofillHints,
              currentEditingValue: _effectiveController.value,
              hintText: widget.decoration?.hintText,
            ),
    );
  }

  InputDecoration _effectiveDecoration() =>
      (widget.decoration ?? const InputDecoration()).copyWith(
        enabled: _isEnabled,
        hintMaxLines: widget.decoration?.hintMaxLines ?? widget.maxLines,
      );

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final platform = Theme.of(context).visualPlatform;
    final apple =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    forcePressEnabled = platform == TargetPlatform.iOS;
    final selectionStyle = DefaultSelectionStyle.of(context);
    final style = AppTextStyle.body
        .of(context)
        .copyWith(
          color: _isEnabled
              ? colorScheme.onSurface
              : colorScheme.onSurface.withValues(alpha: 0.38),
        )
        .merge(widget.style);
    final controller = _effectiveController;
    final focusNode = _effectiveFocusNode;
    final selectionColor =
        selectionStyle.selectionColor ?? textSelectionColorOf(colorScheme);
    VoidCallback? gainAccessibilityFocus;
    VoidCallback? loseAccessibilityFocus;
    if (isDesktopPlatform) {
      gainAccessibilityFocus = () {
        if (!focusNode.hasFocus && focusNode.canRequestFocus) {
          focusNode.requestFocus();
        }
      };
      loseAccessibilityFocus = focusNode.unfocus;
    }

    Widget child = RepaintBoundary(
      child: EditableText(
        key: editableTextKey,
        readOnly: widget.readOnly || !_isEnabled,
        showCursor: widget.showCursor,
        showSelectionHandles: _showSelectionHandles,
        controller: controller,
        focusNode: focusNode,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        textCapitalization: widget.textCapitalization,
        style: style,
        textAlign: widget.textAlign,
        autofocus: widget.autofocus,
        autocorrect: widget.autocorrect,
        maxLines: widget.maxLines,
        minLines: widget.minLines,
        selectionColor: focusNode.hasFocus ? selectionColor : null,
        selectionControls: textSelectionControlsFor(platform),
        onChanged: widget.onChanged,
        onSelectionChanged: _handleSelectionChanged,
        onSubmitted: widget.onSubmitted,
        onSelectionHandleTapped: _handleSelectionHandleTapped,
        inputFormatters: widget.inputFormatters,
        rendererIgnoresPointer: true,
        mouseCursor: MouseCursor.defer,
        cursorWidth: widget.cursorWidth,
        cursorColor: selectionStyle.cursorColor ?? colorScheme.primary,
        cursorOpacityAnimates: !isDesktopPlatform,
        cursorOffset: apple
            ? Offset(
                _appleCursorOffset / MediaQuery.devicePixelRatioOf(context),
                0,
              )
            : null,
        paintCursorAboveText: apple,
        backgroundCursorColor: _backgroundCursorColor,
        keyboardAppearance: colorScheme.brightness,
        enableInteractiveSelection: true,
        scrollPhysics: widget.scrollPhysics,
        autofillHints: widget.autofillHints,
        autofillClient: this,
        autocorrectionTextRectColor: platform == TargetPlatform.iOS
            ? selectionColor
            : null,
        contextMenuBuilder: TextSelectionMenu.editableText,
        magnifierConfiguration: _loupeConfiguration,
        scrollBehavior: ScrollConfiguration.of(context).copyWith(
          scrollbars: widget.maxLines != 1,
          overscroll: false,
          dragDevices: _fieldDragDevices,
        ),
      ),
    );

    if (widget.decoration != null) {
      child = AnimatedBuilder(
        animation: Listenable.merge([focusNode, controller]),
        builder: (context, child) => InputDecorator(
          decoration: _effectiveDecoration(),
          baseStyle: widget.style,
          textAlign: widget.textAlign,
          textAlignVertical: widget.textAlignVertical,
          isHovering: _isHovering,
          isFocused: focusNode.hasFocus,
          isEmpty: controller.value.text.isEmpty,
          child: child,
        ),
        child: child,
      );
    }

    return MouseRegion(
      cursor:
          widget.mouseCursor ??
          (_isEnabled ? SystemMouseCursors.text : SystemMouseCursors.basic),
      onEnter: (_) => _handleHover(true),
      onExit: (_) => _handleHover(false),
      child: TextFieldTapRegion(
        child: IgnorePointer(
          ignoring: !_isEnabled,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, child) => Semantics(
              enabled: _isEnabled,
              currentValueLength: _currentLength,
              onTap: widget.readOnly
                  ? null
                  : () {
                      if (!controller.selection.isValid) {
                        controller.selection = TextSelection.collapsed(
                          offset: controller.text.length,
                        );
                      }
                      _editableText?.requestKeyboard();
                    },
              onDidGainAccessibilityFocus: gainAccessibilityFocus,
              onDidLoseAccessibilityFocus: loseAccessibilityFocus,
              onFocus: _isEnabled
                  ? () {
                      if (focusNode.canRequestFocus && !focusNode.hasFocus) {
                        focusNode.requestFocus();
                      } else if (!widget.readOnly) {
                        _editableText?.requestKeyboard();
                      }
                    }
                  : null,
              child: child,
            ),
            child: _gestures.buildGestureDetector(
              behavior: HitTestBehavior.translucent,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

// PrismApp's scroll behavior drags with a mouse too, which here would take the
// drag from selecting text wider than the field.
const _fieldDragDevices = {
  PointerDeviceKind.touch,
  PointerDeviceKind.stylus,
  PointerDeviceKind.invertedStylus,
  PointerDeviceKind.trackpad,
  PointerDeviceKind.unknown,
};
const _appleCursorOffset = -2;
const _backgroundCursorColor = Color(0x99999999);
