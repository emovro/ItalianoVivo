import 'dart:math' as math;

import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart';

/// Feedback that needs no answer: a banner at the top that goes by itself,
/// rather than a dialog the user has to dismiss.
void showNotice(BuildContext context, String text, {bool error = false}) {
  BannerHost.maybeOf(
    context,
  )?.show(text, level: error ? BannerLevel.error : BannerLevel.info);
}

/// What went wrong, in the words chosen for it rather than a debug dump.
String italianoErrorText(Object error) {
  if (error is AppException) {
    return error.message;
  }
  if (error is PlatformException) {
    final message = error.message?.trim();
    if (message != null && message.isNotEmpty) {
      return message;
    }
  }
  return '$error';
}

/// Whether [error] is an AI failure the AI settings put right: no key, a key
/// refused, or a model or an address that is not there.
bool italianoNeedsAiSettings(Object error) =>
    error is AppException && error.needsSettings;

/// What a page shows until the library has loaded: a spinner, or why it
/// could not load.
class ItalianoLoading extends StatelessWidget {
  const ItalianoLoading({super.key, required this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return Center(
      child: error == null
          ? const ActivityIndicator.page()
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: AppTextStyle.body.of(context),
              ),
            ),
    );
  }
}

/// Says [text] in the language being learned; when it cannot be said, the
/// banner says why.
Future<void> speakWord(BuildContext context, String text) async {
  if (text.trim().isEmpty || await Italiano.speak(text)) {
    return;
  }
  if (context.mounted) {
    showNotice(
      context,
      '发音失败：请联网，或在系统设置里安装${Italiano.language.name}语音',
      error: true,
    );
  }
}

String italianoText(Map<String, dynamic> word, String key) {
  final value = word[key];
  return value == null ? '' : value.toString();
}

int italianoId(Map<String, dynamic> word) {
  final value = word['id'];
  return value is num ? value.toInt() : 0;
}

/// The maps in a decoded JSON list, keyed by strings.
List<Map<String, dynamic>> italianoMaps(Object? value) {
  if (value is! List) {
    return const [];
  }
  return [
    for (final item in value)
      if (item is Map) item.map((key, val) => MapEntry(key.toString(), val)),
  ];
}

/// Comes up from a little below and fades in, each a beat after the one
/// before: a practice question's answers arrive one by one rather than all
/// at once.
class Appear extends StatelessWidget {
  const Appear({super.key, required this.index, required this.child});

  static const _beat = 70;
  static const _total = 440;

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motionDuration(const Duration(milliseconds: _total)),
      curve: Interval(
        math.min(0.6, index * _beat / _total),
        1,
        curve: Curves.easeOutCubic,
      ),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// A one-off movement the moment an answer lands: a small swell for the right
/// one, a shake for the wrong. Built before the answer, with [landed] false,
/// it holds still until that turns true, and what is under it keeps its state.
class Pulse extends StatelessWidget {
  const Pulse({
    super.key,
    required this.shake,
    this.landed = true,
    required this.child,
  });

  final bool shake;
  final bool landed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: landed ? 1 : 0),
      duration: context.motionDuration(
        Duration(milliseconds: shake ? 430 : 360),
      ),
      builder: (context, t, child) => shake
          ? Transform.translate(
              offset: Offset(math.sin(t * math.pi * 4) * 10 * (1 - t), 0),
              child: child,
            )
          : Transform.scale(
              scale: 1 + math.sin(t * math.pi) * 0.04,
              child: child,
            ),
      child: child,
    );
  }
}
