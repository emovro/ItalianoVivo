import 'dart:math' as math;

import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';

/// How much of a wallet card shows under the next one, and how tall a card
/// is whole: the last card shows all of it.
const walletPeek = 64.0;
const walletCardHeight = 116.0;
const _cardRadius = 22.0;

/// The most of a card's top row its word takes; what it means has the rest.
const _wordShare = 0.6;

// How a card trails the list's movement: by the share of it its distance
// from the finger over [_waveReach] gives, up to [_waveMost] of it and
// [_waveLimit] in all, and back on a spring that rings a little. Kept small
// and quick: cards trailing by half the movement, up to 40, and settling
// slowly made the whole list feel as if it stuck to the finger.
const _waveReach = 800.0;
const _waveMost = 0.25;
const _waveLimit = 18.0;
const _waveStiffness = 260.0;
const _waveDamping = 17.7;

/// Lets the wallet's cards trail behind as the list moves, each by more the
/// farther it lies from the finger, and spring back into place: a scroll runs
/// through the stack as a wave, the cards spreading out on the one side of
/// the finger and crowding together on the other, and rippling as they
/// settle. Each card is drawn by a [WalletSlot].
class WalletWave extends ChangeNotifier {
  WalletWave(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  final _slots = <_RenderWalletSlot>{};
  final _lags = <int, _Lag>{};
  double? _finger;
  double? _offset;
  var _ticked = Duration.zero;

  /// Where the finger now is, on screen; the list keeps going from where it
  /// last was once let go.
  void touch(double y) => _finger = y;

  /// The list has moved to [offset].
  void scrolled(double offset) {
    final last = _offset;
    _offset = offset;
    final finger = _finger;
    if (last == null || finger == null) {
      return;
    }
    final moved = offset - last;
    if (moved == 0) {
      return;
    }
    for (final slot in _slots) {
      if (!slot.attached || !slot.hasSize) {
        continue;
      }
      final y = slot.localToGlobal(Offset(0, slot.size.height / 2)).dy;
      final share = math.min((y - finger).abs() / _waveReach, _waveMost);
      if (share <= 0) {
        continue;
      }
      final lag = _lags.putIfAbsent(slot.index, _Lag.new);
      lag.by = (lag.by + moved * share).clamp(-_waveLimit, _waveLimit);
    }
    if (!_ticker.isActive) {
      _ticked = Duration.zero;
      _ticker.start();
    }
    notifyListeners();
  }

  /// Puts every card back in place at once, as the list changes under them.
  void reset() {
    _lags.clear();
    _offset = null;
    if (_ticker.isActive) {
      _ticker.stop();
    }
    notifyListeners();
  }

  /// How far the card at [index] now trails, down the screen.
  double lagOf(int index) => _lags[index]?.by ?? 0;

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _ticked).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _ticked = elapsed;
    if (dt == 0) {
      return;
    }
    _lags.removeWhere((_, lag) {
      lag.speed += (-_waveStiffness * lag.by - _waveDamping * lag.speed) * dt;
      lag.by += lag.speed * dt;
      return lag.by.abs() < 0.05 && lag.speed.abs() < 0.5;
    });
    notifyListeners();
    if (_lags.isEmpty) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _Lag {
  double by = 0;
  double speed = 0;
}

/// The place of the wallet's card at [index], which draws the card as far
/// down from it as the card trails ([WalletWave]). The card is pressed and
/// opened at its place.
class WalletSlot extends SingleChildRenderObjectWidget {
  const WalletSlot({
    super.key,
    required this.wave,
    required this.index,
    super.child,
  });

  final WalletWave wave;
  final int index;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWalletSlot(wave, index);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderWalletSlot)
      ..wave = wave
      ..index = index;
  }
}

class _RenderWalletSlot extends RenderProxyBox {
  _RenderWalletSlot(this._wave, this._index);

  WalletWave _wave;

  set wave(WalletWave value) {
    if (identical(value, _wave)) {
      return;
    }
    if (attached) {
      _leave();
      _wave = value;
      _join();
    } else {
      _wave = value;
    }
    markNeedsPaint();
  }

  int _index;

  int get index => _index;

  set index(int value) {
    if (value == _index) {
      return;
    }
    _index = value;
    markNeedsPaint();
  }

  void _join() {
    _wave._slots.add(this);
    _wave.addListener(markNeedsPaint);
  }

  void _leave() {
    _wave._slots.remove(this);
    _wave.removeListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child != null) {
      context.paintChild(child, offset + Offset(0, _wave.lagOf(_index)));
    }
  }
}

/// One word's card in the wallet: the word along the top, which is all that
/// shows of it under the next card, and its tags below. Tapped, it grows into
/// the word's page, carrying the word up to the page's title; closed, the
/// page goes back into the wallet as this card, down into its place from
/// above and in behind the card over it.
class WordWalletCard extends StatefulWidget {
  const WordWalletCard({
    super.key,
    required this.word,
    required this.last,
    required this.onOpen,
  });

  final Map<String, dynamic> word;

  /// Whether it is the wallet's last card, which no other lies over.
  final bool last;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  State<WordWalletCard> createState() => _WordWalletCardState();
}

class _WordWalletCardState extends State<WordWalletCard> {
  final _cardKey = GlobalKey();
  final _wordKey = GlobalKey();

  // True while the page goes back into the card: the card leaves its place
  // empty until the page has slid into it, and the word its own until the
  // word has ridden back. Left undisposed, as that page may outlive the card.
  final _out = ValueNotifier(false);
  final _away = ValueNotifier(false);

  // The page grows out of the whole card, the part under the next one too,
  // and carries the word up to its title.
  void _open() {
    final card = _cardKey.currentContext;
    if (card == null) {
      return;
    }
    Haptics.tap();
    PressOrigin.record(
      card,
      carry: _wordKey,
      away: _away,
      radius: _cardRadius,
      pocket: widget.last ? null : walletPeek,
      out: _out,
    );
    widget.onOpen(widget.word);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final word = widget.word;
    final tags = [
      for (final key in const ['pos', 'difficulty', 'category'])
        if (italianoText(word, key) case final tag when tag.isNotEmpty) tag,
    ];
    return OverflowBox(
      alignment: Alignment.topCenter,
      minHeight: walletCardHeight,
      maxHeight: walletCardHeight,
      child: _Hidden(
        when: _out,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _open,
          // A plain rounded rectangle and one shadow cast up over the card
          // before: the cheapest shadow there is, as a screen holds many. On
          // a dark page a shadow that light is lost and the cards run into
          // one another: there it is as deep as a dashboard card's, and the
          // edge catches more light.
          child: DecoratedBox(
            key: _cardKey,
            decoration: BoxDecoration(
              color: SurfaceLevel.card.colorOf(colorScheme),
              borderRadius: const BorderRadius.all(
                Radius.circular(_cardRadius),
              ),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(
                  alpha: dark ? 0.6 : 0.35,
                ),
                width: 0.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.shadow.withValues(
                    alpha: dark ? 0.55 : 0.09,
                  ),
                  blurRadius: 14,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The word, and what it means at the other end, so a look
                  // down the wallet goes over both.
                  SizedBox(
                    height: walletPeek,
                    child: LayoutBuilder(
                      builder: (context, constraints) => Row(
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth * _wordShare,
                            ),
                            child: _Hidden(
                              when: _away,
                              child: Text(
                                italianoText(word, 'italian'),
                                key: _wordKey,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.headline
                                    .of(context, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              italianoText(word, 'chinese'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: AppTextStyle.subheadline
                                  .of(context)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (tags.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final tag in tags) DashboardChip(label: tag),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child], not drawn while [when] is true.
class _Hidden extends StatelessWidget {
  const _Hidden({required this.when, required this.child});

  final ValueListenable<bool> when;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: when,
      builder: (context, hidden, child) =>
          Opacity(opacity: hidden ? 0 : 1, child: child),
      child: child,
    );
  }
}
