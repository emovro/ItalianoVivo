part of 'liquid_glass.dart';

// A capture shrinks while a sigma of its frost still spans two of its own
// pixels; at one, where g1455 records its regular finish, text under dark glass
// shows blocks. g1455 measured no divisor past _maxDivisor.
const double _captureFrost = 2;
const int _maxDivisor = 8;
const double _maxCaptureSide = 2048;
// The blur of a downscaled capture read linearly, in its own pixels.
const double _captureSoftness = 0.5;
// How far content may paint past the bounds its layer was recorded for.
const double _overflow = 64;
// Impeller keeps the targets of layers and of their blurs by size for a few
// frames: a layer resized as content moves would miss them every frame.
const double _atlasStep = 32;
// Past this many sigmas of its frost a pane takes under 1% of what it reads, so
// one painted there does not raise it a level.
const double _levelReach = 2.5;
const double _heldFrostShare = 0.9;
// Offsets into a pane's mapping, in the order of the shader's uniforms.
const _hazeSample = 10;
const _hazeShare = 18;
const _veilColor = 19;
const _noHaze = <double>[0, 0, 1, 1, 0, 0, 0, 0];

/// Draws the panes below from one capture of what lies behind them, taken as
/// the frame is composited, in place of each pane reading the backdrop. Only
/// one may enclose a pane.
class LiquidGlassHost extends StatelessWidget {
  const LiquidGlassHost({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _LiquidGlassHostBox(
      enabled: enabled,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      quality: LiquidGlassScope.qualityOf(context),
      child: child,
    );
  }
}

/// Fades [child] as [FadeTransition] does, but as Core Animation fades a layer:
/// the panes within still bend what lies behind it, and fade with the rest.
class LiquidGlassFade extends SingleChildRenderObjectWidget {
  const LiquidGlassFade({super.key, required this.opacity, super.child});

  final Animation<double> opacity;

  /// [PaintingContext.pushOpacity] for a render object, fading as this does.
  static void push(
    PaintingContext context,
    Offset offset,
    int alpha,
    PaintingContextCallback painter,
  ) {
    context.pushLayer(
      _LiquidGlassFadeLayer()
        ..alpha = alpha
        ..offset = offset,
      painter,
      Offset.zero,
    );
  }

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderLiquidGlassFade(opacity);
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLiquidGlassFade).opacity = opacity;
  }
}

class _RenderLiquidGlassFade extends RenderProxyBox {
  _RenderLiquidGlassFade(this._opacity);

  final _layer = LayerHandle<_LiquidGlassFadeLayer>();

  Animation<double> _opacity;
  set opacity(Animation<double> value) {
    if (value == _opacity) {
      return;
    }
    if (attached) {
      _opacity.removeListener(_handleOpacity);
      value.addListener(_handleOpacity);
    }
    _opacity = value;
    _handleOpacity();
  }

  int get _alpha =>
      ui.Color.getAlphaFromOpacity(_opacity.value.clamp(0.0, 1.0));

  late bool _visible = _alpha != 0;

  void _handleOpacity() {
    markNeedsPaint();
    final visible = _alpha != 0;
    if (visible != _visible) {
      _visible = visible;
      markNeedsSemanticsUpdate();
    }
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _opacity.addListener(_handleOpacity);
    _handleOpacity();
  }

  @override
  void detach() {
    _opacity.removeListener(_handleOpacity);
    super.detach();
  }

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final alpha = _alpha;
    if (child == null || alpha == 0) {
      _layer.layer = null;
      return;
    }
    final layer = _layer.layer ??= _LiquidGlassFadeLayer();
    layer
      ..alpha = alpha
      ..offset = offset;
    context.pushLayer(layer, super.paint, Offset.zero);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_visible) {
      super.visitChildrenForSemantics(visitor);
    }
  }
}

class _LiquidGlassFadeLayer extends OpacityLayer {}

/// Dims what it covers by [color], under [child], as a modal barrier does. An
/// even scrim blurs to itself, so a pane above takes it from the shader rather
/// than its capture, and a scrim fading renews none.
class LiquidGlassVeil extends SingleChildRenderObjectWidget {
  const LiquidGlassVeil({super.key, required this.color, super.child});

  final Animation<Color?> color;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderLiquidGlassVeil(color);
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLiquidGlassVeil).color = color;
  }
}

class _RenderLiquidGlassVeil extends RenderProxyBox {
  _RenderLiquidGlassVeil(this._color);

  final _layer = LayerHandle<_LiquidGlassVeilLayer>();

  Animation<Color?> _color;
  set color(Animation<Color?> value) {
    if (value == _color) {
      return;
    }
    if (attached) {
      _color.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _color = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _color.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _color.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final color = _color.value;
    if (color == null || color.a == 0) {
      _layer.layer = null;
    } else {
      final layer = _layer.layer ??= _LiquidGlassVeilLayer();
      layer
        ..color = color
        ..rect = offset & size;
      context.pushLayer(
        layer,
        (context, _) =>
            context.canvas.drawRect(layer.rect, Paint()..color = color),
        Offset.zero,
      );
    }
    super.paint(context, offset);
  }
}

class _LiquidGlassVeilLayer extends ContainerLayer {
  Color color = const Color(0x00000000);
  Rect rect = Rect.zero;
}

/// Marks [rect], with corners of [radius], as filled opaque from here up, as a
/// floating card fills its place over the page that opened it. Panes painted
/// before it and wholly under it cannot be seen: the host neither captures nor
/// draws them, where it would otherwise do both on every frame for nothing.
abstract final class LiquidGlassCover {
  static void push(PaintingContext context, Rect rect, double radius) {
    context.pushLayer(
      _LiquidGlassCoverLayer()
        ..rect = rect
        ..radius = radius,
      (_, _) {},
      Offset.zero,
    );
  }
}

class _LiquidGlassCoverLayer extends ContainerLayer {
  Rect rect = Rect.zero;
  double radius = 0;

  /// The cover on the host, its corners taken twice as round as they are, so
  /// that the rounded superellipse it stands for holds the whole of it.
  RRect _on(Matrix4 toHost) {
    final m = toHost.storage;
    return RRect.fromRectXY(
      MatrixUtils.transformRect(toHost, rect),
      2 * radius * m[0].abs(),
      2 * radius * m[5].abs(),
    );
  }
}

/// A cover on the host, over the first [above] panes found, cut to [clip] by
/// the layers that hold it, which [chain] lists.
typedef _Cover = ({
  int above,
  RRect shape,
  Rect clip,
  _LiquidGlassCoverLayer layer,
  Set<ContainerLayer> chain,
});

/// Whether [cover] hides the whole of [rect].
bool _holds(_Cover cover, Rect rect) =>
    _encloses(cover.clip, rect) &&
    cover.shape.contains(rect.topLeft) &&
    cover.shape.contains(rect.topRight) &&
    cover.shape.contains(rect.bottomLeft) &&
    cover.shape.contains(rect.bottomRight);

class _LiquidGlassHostBox extends SingleChildRenderObjectWidget {
  const _LiquidGlassHostBox({
    required this.enabled,
    required this.devicePixelRatio,
    required this.quality,
    super.child,
  });

  final bool enabled;
  final double devicePixelRatio;
  final LiquidGlassQuality quality;

  @override
  _RenderLiquidGlassHost createRenderObject(BuildContext context) {
    return _RenderLiquidGlassHost(
      enabled: enabled,
      devicePixelRatio: devicePixelRatio,
      quality: quality,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLiquidGlassHost renderObject,
  ) {
    renderObject
      ..enabled = enabled
      ..devicePixelRatio = devicePixelRatio
      ..quality = quality;
  }
}

class _RenderLiquidGlassHost extends RenderProxyBox {
  _RenderLiquidGlassHost({
    required bool enabled,
    required double devicePixelRatio,
    required LiquidGlassQuality quality,
  }) : _enabled = enabled,
       _devicePixelRatio = devicePixelRatio,
       _quality = quality;

  final _layer = LayerHandle<_LiquidGlassHostLayer>();

  bool _enabled;
  set enabled(bool value) {
    if (value == _enabled) {
      return;
    }
    _enabled = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) {
      return;
    }
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  LiquidGlassQuality _quality;
  set quality(LiquidGlassQuality value) {
    if (value == _quality) {
      return;
    }
    _quality = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _enabled;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_enabled) {
      _release();
      super.paint(context, offset);
      return;
    }
    final layer = _layer.layer ??= _LiquidGlassHostLayer();
    layer
      ..devicePixelRatio = _devicePixelRatio
      ..quality = _quality
      ..bounds = offset & size;
    context.pushLayer(layer, super.paint, offset);
  }

  // A pane captured on a pass still current would keep drawing from it.
  void _release() {
    if (_layer.layer != null) {
      _layer.layer = null;
      _LiquidGlassHostLayer._pass++;
    }
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }
}

class _LiquidGlassHostLayer extends ContainerLayer {
  static int _pass = 0;

  double devicePixelRatio = 1;
  LiquidGlassQuality quality = LiquidGlassQuality.ultra;
  Rect bounds = Rect.zero;

  // The captures of each group's panes and of each pane in none, by level,
  // and what each was taken of.
  final _atlases = <Object, ({ui.Image image, List<Object?> drawn})>{};

  // A pane that leaves the tree but lives on, as under a route that covers it,
  // would hold the atlas it last drew from until it painted again.
  var _panes = <_LiquidGlassLayer>{};

  // Where on the host what each container walked this pass may show, or null
  // where it holds nothing that shows: a replay passes over a container that
  // shows nowhere near its pane rather than walk all of it (_Replay._near).
  final _shown = Map<ContainerLayer, Rect?>.identity();

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (!_hasHostAbove) {
      _capture();
    }
    super.addToScene(builder);
  }

  bool get _hasHostAbove {
    for (Layer? above = parent; above != null; above = above.parent) {
      if (above is _LiquidGlassHostLayer) {
        return true;
      }
    }
    return false;
  }

  @override
  void dispose() {
    for (final pane in _panes) {
      pane._dropCaptured();
    }
    _panes = {};
    for (final atlas in _atlases.values) {
      atlas.image.dispose();
    }
    _atlases.clear();
    super.dispose();
  }

  /// A pane over one painted before it in the same root, but for one of its
  /// own group, sits a level above it, and reads a capture with that one drawn
  /// as glass.
  void _capture() {
    try {
      _captureAll();
    } finally {
      // Let go of this frame's layers, which the next walk finds anew.
      _shown.clear();
    }
  }

  void _captureAll() {
    _pass++;
    final found = <_Behind>[];
    final covers = <_Cover>[];
    _gather(
      this,
      Matrix4.identity(),
      this,
      Matrix4.identity(),
      [],
      found,
      covers,
    );
    final panes = {for (final entry in found) entry.pane};
    for (final pane in _panes.difference(panes)) {
      pane._dropCaptured();
    }
    _panes = panes;
    final placed = <_Behind>[];
    for (final (index, entry) in found.indexed) {
      if (_covered(index, entry, covers)) {
        entry.pane._captureNothing(_pass);
      } else if (_place(entry)) {
        placed.add(entry);
        entry.under = _coverUnder(index, entry, covers);
        if (entry.style.haze > 0) {
          final haze = _Behind.hazeOf(entry);
          if (_place(haze)) {
            haze.under = _coverUnder(index, haze, covers);
            entry.haze = haze;
          }
        }
      } else {
        entry.pane._captureNothing(_pass);
      }
    }
    var levels = 0;
    for (final (index, entry) in placed.indexed) {
      final group = entry.pane.group;
      for (final before in placed.take(index)) {
        if ((identical(entry.root, this) ||
                before.ancestors.contains(entry.root)) &&
            (group == null || !identical(before.pane.group, group)) &&
            before.device.overlaps(entry.reach)) {
          entry.level = math.max(entry.level, before.level + 1);
        }
      }
      levels = math.max(levels, entry.level + 1);
    }
    final live = <Object>{};
    // A level's panes are all taken before any of them is drawn, so none of
    // them shows in another's capture.
    for (var level = 0; level < levels; level++) {
      final members = [
        for (final entry in placed)
          if (entry.level == level) entry,
      ];
      final batches = <Object, List<_Behind>>{};
      for (final entry in members) {
        (batches[(level, entry.pane.group ?? entry.pane)] ??= []).add(entry);
      }
      for (final MapEntry(:key, :value) in batches.entries) {
        live.add(key);
        _snapshot(key, value);
      }
      for (final entry in members) {
        _publish(entry);
      }
    }
    _atlases.removeWhere((key, atlas) {
      if (live.contains(key)) {
        return false;
      }
      atlas.image.dispose();
      return true;
    });
  }

  /// Whether [entry], the [index]th pane found, lies wholly under an opaque
  /// cover painted after it, where nothing of it can show.
  static bool _covered(int index, _Behind entry, List<_Cover> covers) {
    final pane = entry.device.inflate(2);
    return covers.any((cover) => index < cover.above && _holds(cover, pane));
  }

  /// The topmost cover painted before the [index]th pane found that holds the
  /// whole of what [entry] reads, for a pane that reads from the host itself:
  /// nothing painted before that cover shows in its capture, so none of it is
  /// drawn there, and none of it changing calls for a new one.
  _Cover? _coverUnder(int index, _Behind entry, List<_Cover> covers) {
    if (!identical(entry.root, this)) {
      return null;
    }
    _Cover? under;
    for (final cover in covers) {
      if (cover.above <= index && _holds(cover, entry.slot)) {
        under = cover;
      }
    }
    return under;
  }

  /// Whether what lies at [toHost], under [chain], shows as it was painted: not
  /// turned or tilted, and under no fade.
  static bool _showsAsPainted(Matrix4 toHost, List<ContainerLayer> chain) {
    final m = toHost.storage;
    return m[1] == 0 &&
        m[4] == 0 &&
        m[3] == 0 &&
        m[7] == 0 &&
        !chain.any(
          (layer) =>
              layer is _LiquidGlassFadeLayer && (layer.alpha ?? 255) < 255,
        );
  }

  /// [clip] is what the layers above [layer] leave of the host, on the host.
  /// Answers where on the host what [layer] holds may show, as a replay finds
  /// it ([_Replay._shows]), or null where it holds nothing that shows, and
  /// keeps that in [_shown].
  Rect? _gather(
    ContainerLayer layer,
    Matrix4 toHost,
    ContainerLayer root,
    Matrix4 rootToHost,
    List<ContainerLayer> chain,
    List<_Behind> found,
    List<_Cover> covers, [
    Rect clip = Rect.largest,
  ]) {
    chain.add(layer);
    Rect? shown;
    for (Layer? child = layer.firstChild; child != null;) {
      switch (child) {
        // Only over the host's own picture, with nothing drawing it offscreen,
        // is a cover as opaque as it was painted.
        case final _LiquidGlassCoverLayer cover
            when identical(root, this) && _showsAsPainted(toHost, chain):
          covers.add((
            above: found.length,
            shape: cover._on(toHost),
            clip: clip,
            layer: cover,
            chain: chain.toSet(),
          ));
        case final _LiquidGlassLayer pane:
          final style = switch (quality) {
            LiquidGlassQuality.standard => pane.style._standard,
            LiquidGlassQuality.ultra => pane.style,
          };
          final storage = toHost.storage;
          final stretch = math.max(storage[0].abs(), storage[5].abs());
          found.add(
            _Behind(
              pane,
              pane.steadyFrost && stretch > 0
                  ? style.copyWith(
                      blur: style.blur / stretch,
                      hazeBlur: style.hazeBlur / stretch,
                    )
                  : style,
              toHost,
              root,
              rootToHost,
              chain.toSet(),
            ),
          );
          final rect = MatrixUtils.transformRect(toHost, pane.rect);
          shown = shown == null ? rect : shown.expandToInclude(rect);
        case final PictureLayer recorded:
          final rect = MatrixUtils.transformRect(
            toHost,
            recorded.canvasBounds.inflate(_overflow),
          );
          shown = shown == null ? rect : shown.expandToInclude(rect);
        case final ContainerLayer container:
          final offscreen = _drawsOffscreen(container);
          final bounds = container.describeClipBounds();
          final rect = _gather(
            container,
            _within(container, toHost),
            offscreen ? container : root,
            offscreen ? toHost : rootToHost,
            chain,
            found,
            covers,
            bounds == null
                ? clip
                : clip.intersect(MatrixUtils.transformRect(toHost, bounds)),
          );
          if (rect != null) {
            shown = shown == null ? rect : shown.expandToInclude(rect);
          }
      }
      child = child.nextSibling;
    }
    chain.removeLast();
    _shown[layer] = shown;
    return shown;
  }

  /// Snaps the slot to the capture's pixels, so that content holding still
  /// lands on the same ones while the pane moves. A pane with a hold keeps
  /// its slot while it fits inside at no more frost, nor much less, as a
  /// spring settling past its card would need, rather than glass fading.
  bool _place(_Behind entry) {
    final pane = entry.pane;
    final style = entry.style;
    final hazed = entry.hazed;
    final blur = hazed ? style.hazeBlur : style.blur;
    final storage = entry.toHost.storage;
    final stretch = math.max(storage[0].abs(), storage[5].abs());
    final device = entry.device;
    if (stretch == 0 || device.isEmpty || !device.overlaps(bounds)) {
      pane
        .._held = null
        .._heldHaze = null;
      return false;
    }
    final hold = pane.hold;
    final sweep = hold == null
        ? device
        : device.expandToInclude(MatrixUtils.transformRect(entry.toHost, hold));
    final bend = math.max(0.0, -style.refraction) + style.dispersion;
    final reach = (3 * (blur + style.rimBlur) + bend + 2) * stretch;
    entry.reach = sweep.inflate(
      (_levelReach * (blur + style.rimBlur) + bend) * stretch,
    );
    final needed = device.inflate(reach).intersect(bounds);
    final covered = sweep.inflate(reach).intersect(bounds);
    final longest = math.max(covered.width, covered.height) * devicePixelRatio;
    final captured = !hazed && hold != null && pane.program != null
        ? math.min(blur, pane.holdFrost ?? blur)
        : blur;
    final divisor = math.max(
      math.min(
        _maxDivisor,
        math.max(
          1,
          (captured * stretch * devicePixelRatio / _captureFrost).floor(),
        ),
      ),
      (longest / _maxCaptureSide).ceil(),
    );
    final scale = devicePixelRatio / divisor;
    final frost = captured * stretch * scale;
    final softness = divisor > 1 ? _captureSoftness : 0.0;
    final blurSigma = frost > softness
        ? math.sqrt(frost * frost - softness * softness)
        : 0.0;
    final held = hazed ? pane._heldHaze : pane._held;
    final _Placement placement;
    if (hold != null &&
        held != null &&
        held.texelsPerDp == scale &&
        held.blurSigma >= blurSigma &&
        blurSigma >= held.blurSigma * _heldFrostShare &&
        _encloses(held.slot, needed)) {
      placement = held;
    } else {
      final left = (covered.left * scale).floorToDouble();
      final top = (covered.top * scale).floorToDouble();
      final right = (covered.right * scale).ceilToDouble();
      final bottom = (covered.bottom * scale).ceilToDouble();
      placement = (
        slot: Rect.fromLTRB(
          left / scale,
          top / scale,
          right / scale,
          bottom / scale,
        ),
        texels: Size(right - left, bottom - top),
        texelsPerDp: scale,
        heldFrost: math.max(frost, softness),
        blurSigma: blurSigma,
      );
    }
    if (hazed) {
      pane._heldHaze = hold == null ? null : placement;
    } else {
      pane._held = hold == null ? null : placement;
    }
    entry
      ..texelsPerDp = placement.texelsPerDp
      ..heldFrost = placement.heldFrost
      ..blurSigma = placement.blurSigma
      ..slot = placement.slot
      ..texels = placement.texels;
    return true;
  }

  /// Takes the capture the panes of [batch] draw from, under [key]: each one's
  /// slot and under it the slot of its haze, each blurred as it reads, in one
  /// image of their own. Panes of one group, which move together, share an
  /// image; any other pane has one to itself. A batch whose slots show what
  /// they showed last time keeps its image, and one that changes takes no
  /// other's capture with it: one image for a whole level had every pane in it
  /// drawn again, still ones and covered ones as well, on every frame any one
  /// of them moved.
  void _snapshot(Object key, List<_Behind> batch) {
    final slots = [
      for (final entry in batch) ...[entry, ?entry.haze],
    ];
    double step(double extent) => (extent / _atlasStep).ceil() * _atlasStep;
    var bottom = 0.0;
    var width = 0.0;
    for (final slot in slots) {
      slot.place = Offset(0, bottom) & slot.texels;
      bottom += slot.texels.height;
      width = math.max(width, slot.texels.width);
    }
    final size = Size(step(width), step(bottom));
    final drawn = <Object?>[size];
    final pictures = <ui.Picture>[];
    for (final slot in slots) {
      final band = slot.place.size;
      drawn
        ..add(slot.blurSigma)
        ..add(slot.place)
        ..add(slot.slot)
        ..addAll(slot.rootToHost.storage);
      final recorder = ui.PictureRecorder();
      // Impeller scales a wide blur to what its layer covers (architecture.md).
      final canvas = Canvas(recorder)
        ..drawRect(
          Offset.zero & band,
          Paint()
            ..color = Colors.transparent
            ..blendMode = BlendMode.src,
        )
        ..save()
        ..clipRect(Offset.zero & band)
        ..scale(slot.texelsPerDp)
        ..translate(-slot.slot.left, -slot.slot.top)
        ..transform(slot.rootToHost.storage);
      slot.veil = _Replay(canvas, drawn, slot, _shown).run();
      canvas.restore();
      pictures.add(recorder.endRecording());
    }
    final previous = _atlases[key];
    if (previous != null && listEquals(previous.drawn, drawn)) {
      for (final picture in pictures) {
        picture.dispose();
      }
      for (final entry in batch) {
        entry.atlas = previous.image;
      }
      return;
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final (index, slot) in slots.indexed) {
      final band = slot.place;
      final sigma = slot.blurSigma;
      canvas
        ..save()
        ..clipRect(band);
      if (sigma > 0) {
        canvas.saveLayer(
          band,
          Paint()
            ..imageFilter = ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: TileMode.clamp,
            ),
        );
      }
      // Impeller filters a layer under the transform current at its restore
      // (flutter-upgrade.md).
      canvas
        ..save()
        ..translate(band.left, band.top)
        ..drawPicture(pictures[index])
        ..restore();
      if (sigma > 0) {
        canvas.restore();
      }
      canvas.restore();
      pictures[index].dispose();
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(size.width.toInt(), size.height.toInt());
    picture.dispose();
    previous?.image.dispose();
    _atlases[key] = (image: image, drawn: drawn);
    for (final entry in batch) {
      entry.atlas = image;
    }
  }

  void _publish(_Behind entry) {
    final pane = entry.pane;
    final storage = entry.toHost.storage;
    final haze = entry.haze;
    pane._captureFrom(
      _pass,
      entry.atlas!,
      [
        ..._sampling(entry),
        1 / (devicePixelRatio * math.max(storage[0].abs(), storage[5].abs())),
        entry.heldFrost,
        ...haze == null ? _noHaze : _sampling(haze),
        if (haze == null) 0 else entry.style.haze,
        entry.veil.r,
        entry.veil.g,
        entry.veil.b,
        entry.veil.a,
      ],
      identical(entry.root, this) ? BlendMode.srcOver : BlendMode.src,
      entry.style,
    );
  }

  List<double> _sampling(_Behind slot) {
    final pane = slot.pane;
    final storage = slot.toHost.storage;
    final place = slot.place;
    final scale = slot.texelsPerDp;
    final texelsPerPaneX = storage[0] * scale;
    final texelsPerPaneY = storage[5] * scale;
    final originX =
        place.left +
        (storage[0] * pane.rect.left + storage[12] - slot.slot.left) * scale;
    final originY =
        place.top +
        (storage[5] * pane.rect.top + storage[13] - slot.slot.top) * scale;
    return [
      -originX / texelsPerPaneX,
      -originY / texelsPerPaneY,
      1 / texelsPerPaneX,
      1 / texelsPerPaneY,
      place.left + 0.5,
      place.top + 0.5,
      place.right - 0.5,
      place.bottom - 0.5,
    ];
  }
}

typedef _Placement = ({
  Rect slot,
  Size texels,
  double texelsPerDp,
  double heldFrost,
  double blurSigma,
});

bool _encloses(Rect outer, Rect inner) =>
    outer.left <= inner.left &&
    outer.top <= inner.top &&
    outer.right >= inner.right &&
    outer.bottom >= inner.bottom;

class _Behind {
  _Behind(
    this.pane,
    this.style,
    this.toHost,
    this.root,
    this.rootToHost,
    this.ancestors,
  ) : hazed = false;

  _Behind.hazeOf(_Behind owner)
    : pane = owner.pane,
      style = owner.style,
      toHost = owner.toHost,
      root = owner.root,
      rootToHost = owner.rootToHost,
      ancestors = owner.ancestors,
      hazed = true;

  final _LiquidGlassLayer pane;
  final LiquidGlassStyle style;
  final Matrix4 toHost;

  /// The host, or below it the nearest layer that draws offscreen: a backdrop
  /// filter there would read only that layer's texture.
  final ContainerLayer root;
  final Matrix4 rootToHost;
  final Set<ContainerLayer> ancestors;

  /// Captures the backdrop again for the pane's [LiquidGlassStyle.haze].
  final bool hazed;

  late final Rect device = MatrixUtils.transformRect(toHost, pane.rect);

  /// Where a pane painted before this one would show in what it reads.
  Rect reach = Rect.zero;
  Rect slot = Rect.zero;
  double texelsPerDp = 1;
  double heldFrost = 0;
  double blurSigma = 0;
  Size texels = Size.zero;
  Rect place = Rect.zero;
  int level = 0;
  ui.Image? atlas;
  _Behind? haze;
  Color veil = const Color(0x00000000);

  /// The cover under the pane that hides all painted before it here.
  _Cover? under;
}

/// The transform a layer gives its children, from what it holds now:
/// [Layer.applyTransform] may answer from the frame before.
Matrix4? _geometry(ContainerLayer layer) {
  Matrix4 applied(Layer child) {
    final matrix = Matrix4.identity();
    layer.applyTransform(child, matrix);
    return matrix;
  }

  return switch (layer) {
    TransformLayer(:final transform?, :final offset) =>
      offset == Offset.zero
          ? transform
          : (Matrix4.translationValues(offset.dx, offset.dy, 0)
              ..multiply(transform)),
    OffsetLayer(:final offset) || LeaderLayer(:final offset) =>
      offset == Offset.zero
          ? null
          : Matrix4.translationValues(offset.dx, offset.dy, 0),
    FollowerLayer(:final firstChild?) => applied(firstChild),
    _ => null,
  };
}

Matrix4 _within(ContainerLayer layer, Matrix4 toHost) {
  final geometry = _geometry(layer);
  return geometry == null ? toHost : (toHost.clone()..multiply(geometry));
}

bool _drawsOffscreen(Layer layer) {
  return switch (layer) {
    _LiquidGlassFadeLayer() => false,
    ClipRectLayer(:final clipBehavior) ||
    ClipRRectLayer(:final clipBehavior) ||
    ClipRSuperellipseLayer(:final clipBehavior) ||
    ClipPathLayer(
      :final clipBehavior,
    ) => clipBehavior == Clip.antiAliasWithSaveLayer,
    OpacityLayer(:final alpha) => alpha != null && alpha < 255,
    ColorFilterLayer() ||
    ImageFilterLayer() ||
    ShaderMaskLayer() ||
    BackdropFilterLayer() => true,
    _ => false,
  };
}

/// Redraws onto a capture what a pane's root holds below the pane, as the
/// engine composites it, but for the root's own effect, which the engine
/// applies to the glass as well.
class _Replay {
  _Replay(this.canvas, this.drawn, this.entry, this.shown)
    : _toHost = [entry.rootToHost],
      _cover = entry.under;

  final Canvas canvas;
  final List<Object?> drawn;
  final _Behind entry;

  /// Where what each container holds may show ([_LiquidGlassHostLayer._shown]).
  final Map<ContainerLayer, Rect?> shown;
  final List<Matrix4> _toHost;

  // A layer's effects are applied only once something under it draws.
  final _entered = <(ContainerLayer, Matrix4?, bool)>[];
  final _saves = <int>[];

  Color? _veil;

  // Until it is passed, what is walked lies under it and is not drawn.
  _Cover? _cover;

  /// Replays the slot, answering the veil left for the shader to lay over it.
  Color run() {
    _walk(entry.root, root: true);
    return _veil ?? const Color(0x00000000);
  }

  bool _walk(ContainerLayer layer, {required bool root}) {
    // On the way down to a cover only the cover's own chain is walked, which
    // must reach it however little it holds.
    if (!root &&
        !entry.ancestors.contains(layer) &&
        (!_mayShow(layer) || _cover == null && !_near(layer))) {
      return false;
    }
    final geometry = _geometry(layer);
    final outer = _toHost.last;
    _toHost.add(geometry == null ? outer : (outer.clone()..multiply(geometry)));
    _entered.add((layer, geometry, root));
    var reached = false;
    for (Layer? child = layer.firstChild; child != null && !reached;) {
      final cover = _cover;
      if (cover != null && !identical(child, entry.pane)) {
        // All before the cover lies under it, where nothing of it shows: only
        // the way down to the cover, or to the pane, is walked.
        if (identical(child, cover.layer)) {
          _cover = null;
        } else if (child is ContainerLayer &&
            (cover.chain.contains(child) || entry.ancestors.contains(child))) {
          reached = _walk(child, root: false);
        }
        child = child.nextSibling;
        continue;
      }
      switch (child) {
        case _ when identical(child, entry.pane):
          reached = true;
        case final _LiquidGlassLayer pane
            when pane._capturedPass == _LiquidGlassHostLayer._pass:
          if (pane._captured case final picture? when _shows(pane.rect)) {
            _draw(picture);
          }
        case final PictureLayer recorded:
          if (recorded.picture case final picture?
              when _shows(recorded.canvasBounds.inflate(_overflow))) {
            _draw(picture);
          }
        case final _LiquidGlassVeilLayer veil when _liesEvenly(veil):
          final under = _veil;
          _veil = under == null
              ? veil.color
              : Color.alphaBlend(veil.color, under);
        case final ContainerLayer container:
          reached = _walk(container, root: false);
      }
      child = child.nextSibling;
    }
    _leave();
    _toHost.removeLast();
    return reached;
  }

  bool _mayShow(ContainerLayer layer) {
    if (layer is OpacityLayer && layer.alpha == 0) {
      return false;
    }
    final clip = layer.describeClipBounds();
    return clip == null || _shows(clip);
  }

  /// Whether anything [layer] holds may show in the slot. Nothing in one that
  /// holds nothing near it would be drawn, nor add to [drawn], so it is passed
  /// over whole: a pane at the foot of the screen walks the rows there, not
  /// every row of the page, on every frame.
  bool _near(ContainerLayer layer) {
    if (!shown.containsKey(layer)) {
      return true;
    }
    return shown[layer]?.overlaps(entry.slot) ?? false;
  }

  bool _shows(Rect bounds) =>
      MatrixUtils.transformRect(_toHost.last, bounds).overlaps(entry.slot);

  bool _liesEvenly(_LiquidGlassVeilLayer veil) {
    final toHost = _toHost.last;
    final m = toHost.storage;
    if (m[1] != 0 ||
        m[4] != 0 ||
        m[3] != 0 ||
        m[7] != 0 ||
        !_encloses(MatrixUtils.transformRect(toHost, veil.rect), entry.slot)) {
      return false;
    }
    for (final (index, (layer, _, root)) in _entered.indexed) {
      final clip = layer.describeClipBounds();
      if (!root && _effectOf(layer) != null ||
          clip != null &&
              !_encloses(
                MatrixUtils.transformRect(_toHost[index + 1], clip),
                entry.slot,
              )) {
        return false;
      }
    }
    return true;
  }

  void _draw(ui.Picture picture) {
    // What the canvas has applied so far lay over the veil too, and neither
    // tints nor cuts it.
    if (_veil case final veil?) {
      canvas.drawPaint(Paint()..color = veil);
      drawn.add(veil);
      _veil = null;
    }
    while (_saves.length < _entered.length) {
      _saves.add(_apply(_entered[_saves.length]));
    }
    final shift = _wholeTexelShift();
    canvas
      ..save()
      ..translate(shift.dx, shift.dy)
      ..drawPicture(picture)
      ..restore();
    drawn.add(picture);
  }

  Offset _wholeTexelShift() {
    final m = _toHost.last.storage;
    if (m[1] != 0 || m[4] != 0 || m[3] != 0 || m[7] != 0) {
      return Offset.zero;
    }
    final scale = entry.texelsPerDp;
    double by(double translation, double stretch) {
      final texels = translation * scale;
      return stretch == 0
          ? 0
          : (texels.roundToDouble() - texels) / (scale * stretch);
    }

    return Offset(by(m[12], m[0]), by(m[13], m[5]));
  }

  int _apply((ContainerLayer, Matrix4?, bool) entered) {
    final (layer, geometry, root) = entered;
    var saves = 0;
    if (geometry != null) {
      canvas
        ..save()
        ..transform(geometry.storage);
      drawn.addAll(geometry.storage);
      saves++;
    }
    final effect = root ? null : _effectOf(layer);
    if (effect case (final paint, final key)?) {
      canvas.saveLayer(null, paint);
      drawn
        ..add(layer.runtimeType)
        ..add(key);
      saves++;
    }
    if (_clip(layer)) {
      saves++;
    }
    return saves;
  }

  static (Paint, Object?)? _effectOf(ContainerLayer layer) => switch (layer) {
    OpacityLayer(:final alpha?) when alpha < 255 => (
      Paint()..color = Color.fromARGB(alpha, 0, 0, 0),
      alpha,
    ),
    ColorFilterLayer(:final colorFilter?) => (
      Paint()..colorFilter = colorFilter,
      colorFilter,
    ),
    ImageFilterLayer(:final imageFilter?) => (
      Paint()..imageFilter = imageFilter,
      imageFilter,
    ),
    ShaderMaskLayer(:final shader) => (Paint(), shader),
    _ => null,
  };

  bool _clip(ContainerLayer layer) {
    final Object clip;
    switch (layer) {
      case ClipRectLayer(:final clipRect?, :final clipBehavior)
          when clipBehavior != Clip.none:
        canvas
          ..save()
          ..clipRect(clipRect, doAntiAlias: clipBehavior != Clip.hardEdge);
        clip = clipRect;
      case ClipRSuperellipseLayer(
            :final clipRSuperellipse?,
            :final clipBehavior,
          )
          when clipBehavior != Clip.none:
        canvas
          ..save()
          ..clipRSuperellipse(
            clipRSuperellipse,
            doAntiAlias: clipBehavior != Clip.hardEdge,
          );
        clip = clipRSuperellipse;
      case ClipPathLayer(:final clipPath?, :final clipBehavior)
          when clipBehavior != Clip.none:
        canvas
          ..save()
          ..clipPath(clipPath, doAntiAlias: clipBehavior != Clip.hardEdge);
        clip = clipPath;
      default:
        // Lib clips to no rounded rect, so one a package draws clips by its
        // bounds here.
        final bounds = layer.describeClipBounds();
        if (bounds == null) {
          return false;
        }
        canvas
          ..save()
          ..clipRect(bounds);
        clip = bounds;
    }
    drawn.add(clip);
    return true;
  }

  void _leave() {
    final (layer, _, root) = _entered.removeLast();
    if (_saves.length <= _entered.length) {
      return;
    }
    final saves = _saves.removeLast();
    if (layer case ShaderMaskLayer(
      :final shader?,
      :final maskRect?,
      :final blendMode?,
    ) when !root) {
      canvas
        ..translate(maskRect.left, maskRect.top)
        ..drawRect(
          Offset.zero & maskRect.size,
          Paint()
            ..shader = shader
            ..blendMode = blendMode,
        );
      drawn
        ..add(maskRect)
        ..add(blendMode);
    }
    for (var index = 0; index < saves; index++) {
      canvas.restore();
    }
    drawn.add(saves);
  }
}
