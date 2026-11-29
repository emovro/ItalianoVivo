import 'dart:async';
import 'dart:typed_data';

import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/ai_settings_page.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/features/italiano/thinking_star.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What an import reads its words from.
sealed class ImportSource {
  const ImportSource();
}

/// A word typed in, or text pasted: a page of notes, a chat.
final class TextImport extends ImportSource {
  const TextImport(this.text);

  final String text;
}

/// Photos of notes, as the URIs the platform side handed out.
final class ImageImport extends ImportSource {
  const ImageImport(this.uris);

  final List<String> uris;
}

enum _Phase { analyzing, ready, failed, saving, saved }

/// Reads [source] with the AI, lets the words found be picked, and writes the
/// picked ones into the library. Every way into the library goes through this
/// one page, so it answers the same way wherever it was started from.
///
/// Pops with the number of words kept, or with nothing when none were.
class ImportReviewPage extends ConsumerStatefulWidget {
  const ImportReviewPage({super.key, required this.source});

  final ImportSource source;

  @override
  ConsumerState<ImportReviewPage> createState() => _ImportReviewPageState();
}

class _ImportReviewPageState extends ConsumerState<ImportReviewPage> {
  static const _savedHold = Duration(milliseconds: 1200);

  var _phase = _Phase.analyzing;
  var _previews = <Uint8List>[];
  var _words = <Map<String, dynamic>>[];
  var _selected = <int>{};
  var _notice = '';
  var _savedCount = 0;
  String? _error;
  // Whether the reading failed in a way the AI settings put right.
  var _settingsError = false;

  @override
  void initState() {
    super.initState();
    _analyze();
  }

  /// Words that can still be added: the ones already in the library cannot.
  bool _isNew(int index) => _words[index]['existing'] != true;

  int get _newCount => [
    for (var i = 0; i < _words.length; i++)
      if (_isNew(i)) i,
  ].length;

  Future<void> _analyze() async {
    setState(() {
      _phase = _Phase.analyzing;
      _error = null;
    });
    try {
      final Map<String, dynamic> result;
      switch (widget.source) {
        case TextImport(:final text):
          result = await Italiano.analyzeText(text);
        case ImageImport(:final uris):
          unawaited(_loadPreviews(uris));
          result = await Italiano.analyzeImages(uris);
      }
      if (!mounted) {
        return;
      }
      final words = italianoMaps(result['words']);
      setState(() {
        _words = words;
        _selected = {
          for (var i = 0; i < words.length; i++)
            if (words[i]['existing'] != true) i,
        };
        _notice = result['unreadable']?.toString().trim() ?? '';
        _phase = _Phase.ready;
      });
      Haptics.tap();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = italianoErrorText(error);
        _settingsError = italianoNeedsAiSettings(error);
        _phase = _Phase.failed;
      });
      Haptics.error();
    }
  }

  /// The photos' thumbnails, which are ready long before the AI has read them.
  Future<void> _loadPreviews(List<String> uris) async {
    final previews = <Uint8List>[];
    for (final uri in uris.take(9)) {
      try {
        previews.add(await Italiano.imagePreview(uri));
      } catch (_) {}
      if (!mounted) {
        return;
      }
      setState(() => _previews = List.of(previews));
    }
  }

  void _toggleAll() {
    setState(() {
      if (_selected.length == _newCount) {
        _selected = {};
      } else {
        _selected = {
          for (var i = 0; i < _words.length; i++)
            if (_isNew(i)) i,
        };
      }
    });
  }

  Future<void> _save() async {
    final words = [
      for (final index in _selected.toList()..sort()) _words[index],
    ];
    if (words.isEmpty) {
      return;
    }
    setState(() {
      _phase = _Phase.saving;
      _error = null;
    });
    try {
      final ids = await ref
          .read(italianoProvider.notifier)
          .importNoteWords(words);
      if (!mounted) {
        return;
      }
      Haptics.success();
      setState(() {
        _savedCount = ids.length;
        _phase = _Phase.saved;
      });
      await Future<void>.delayed(_savedHold);
      if (mounted) {
        Navigator.of(context).pop(ids.length);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = italianoErrorText(error);
        _phase = _Phase.ready;
      });
      Haptics.error();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.saved) {
      return Scaffold(title: '识别结果', body: _buildSaved(context));
    }
    final listed =
        (_phase == _Phase.ready || _phase == _Phase.saving) &&
        _words.isNotEmpty;
    // The list opens on a section's own header, which brings its own gap.
    final top = listed && _previews.isEmpty
        ? context.sectionsTopPadding
        : context.contentTopPadding;
    return Scaffold(
      title: '识别结果',
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              top,
              16,
              20 + context.bottomInset + (listed ? 64 : 0),
            ),
            children: [
              if (_previews.isNotEmpty) _buildPreviews(),
              switch (_phase) {
                _Phase.analyzing => _buildAnalyzing(context),
                _Phase.failed => _buildFailed(context),
                _ when _words.isEmpty => _buildNothing(context),
                _ => _buildWords(context),
              },
            ],
          ),
          if (listed)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12 + context.bottomInset,
              child: Center(
                child: PillButton(
                  glyph: AppGlyphs.checkCircle,
                  label: _phase == _Phase.saving
                      ? '收录中…'
                      : _selected.isEmpty
                      ? '没有可收录的词'
                      : '收录 ${_selected.length} 个词',
                  strongFeedback: true,
                  onPressed: _phase == _Phase.saving || _selected.isEmpty
                      ? null
                      : _save,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPreviews() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SizedBox(
        height: 84,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _previews.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, index) => ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(
              _previews[index],
              width: 84,
              height: 84,
              fit: BoxFit.cover,
              // Decoded at the size it is shown, not the photo's.
              cacheWidth: (84 * MediaQuery.devicePixelRatioOf(context)).round(),
            ),
          ),
        ),
      ),
    );
  }

  /// A message that stands alone in the page, under a glyph or the star.
  Widget _buildMessage(
    BuildContext context, {
    required Widget mark,
    required String title,
    String? detail,
    Widget? action,
  }) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 56),
      child: Column(
        children: [
          mark,
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyle.title3.of(context, emphasized: true),
          ),
          if (detail != null && detail.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: AppTextStyle.subheadline
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 24), action],
        ],
      ),
    );
  }

  Widget _buildAnalyzing(BuildContext context) {
    final photos = widget.source is ImageImport;
    return _buildMessage(
      context,
      mark: const ThinkingStar(size: 52),
      title: '正在识别',
      detail: photos ? '照片越多越慢，请稍等' : '马上就好',
    );
  }

  Widget _buildFailed(BuildContext context) {
    return _buildMessage(
      context,
      mark: GlyphIcon(
        AppGlyphs.warning,
        size: 44,
        color: context.colorScheme.error,
      ),
      title: '识别失败',
      detail: _error,
      action: _settingsError
          ? PillButton(
              glyph: AppGlyphs.settings,
              label: '去设置',
              onPressed: _openSettings,
            )
          : PillButton(
              glyph: AppGlyphs.refresh,
              label: '重试',
              onPressed: _analyze,
            ),
    );
  }

  /// The AI settings, for an error they put right; back from them, the words
  /// are read again.
  Future<void> _openSettings() async {
    await BaseNavigator.push<void>(context, const AiSettingsPage());
    if (mounted) {
      _analyze();
    }
  }

  Widget _buildNothing(BuildContext context) {
    return _buildMessage(
      context,
      mark: GlyphIcon(
        AppGlyphs.info,
        size: 44,
        color: context.colorScheme.onSurfaceVariant,
      ),
      title: '没有识别到单词',
      detail: _notice.isEmpty ? '换一段更清晰的文字，或一张更清晰的照片试试。' : _notice,
    );
  }

  Widget _buildWords(BuildContext context) {
    final colorScheme = context.colorScheme;
    final everyNewOne = _selected.length == _newCount;
    return Column(
      children: [
        generateSection(
          title: '识别到 ${_words.length} 个词',
          actions: [
            if (_newCount > 1)
              IconButtonData(
                glyph: everyNewOne ? AppGlyphs.deselect : AppGlyphs.selectAll,
                tooltip: everyNewOne ? '全不选' : '全选',
                onPressed: _phase == _Phase.saving ? null : _toggleAll,
              ),
          ],
          items: [
            for (var i = 0; i < _words.length; i++) _buildRow(context, i),
          ],
          footer: _notice.isEmpty ? null : _notice,
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: colorScheme.error),
          ),
        ],
      ],
    );
  }

  Widget _buildRow(BuildContext context, int index) {
    final word = _words[index];
    final colorScheme = context.colorScheme;
    final known = !_isNew(index);
    final detail = [
      italianoText(word, 'chinese'),
      italianoText(word, 'pos'),
      if (known) '已在词库',
    ].where((text) => text.isNotEmpty).join(' · ');
    return ListItem.checkbox(
      title: Text(
        italianoText(word, 'italian'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: known ? colorScheme.onSurfaceVariant : null,
        ),
      ),
      subtitle: Text(
        detail,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.footnote
            .of(context)
            .copyWith(color: colorScheme.onSurfaceVariant),
      ),
      value: _selected.contains(index),
      onChanged: known || _phase == _Phase.saving
          ? null
          : (value) => setState(() {
              if (value == true) {
                _selected.add(index);
              } else {
                _selected.remove(index);
              }
            }),
    );
  }

  Widget _buildSaved(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Center(
      child: Padding(
        padding: EdgeInsets.only(bottom: 40 + context.bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The mark springs in past its size and settles, as the pages do.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: context.motionDuration(
                const Duration(milliseconds: 640),
              ),
              curve: Curves.elasticOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: const SelectionBadge(),
            ),
            const SizedBox(height: 20),
            Text(
              '已收录 $_savedCount 个词',
              style: AppTextStyle.title3.of(context, emphasized: true),
            ),
            const SizedBox(height: 6),
            Text(
              '可以在「词汇」里找到',
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
