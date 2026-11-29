import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/import_review_page.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The way into the library that sits on the Today page, within one tap of
/// where the app opens: a word typed in, a page pasted, a photo taken or
/// picked. Whatever it is, the words found are shown for picking on the same
/// page as every other import.
///
/// The card holds three buttons and no field. The paste button opens an empty
/// dialog, into which the clipboard goes only when its own button asks for it
/// (a link or anything else on the clipboard is not dropped in to be deleted
/// again by hand), and confirming it recognizes the text at once.
class QuickImportCard extends ConsumerStatefulWidget {
  const QuickImportCard({super.key});

  @override
  ConsumerState<QuickImportCard> createState() => _QuickImportCardState();
}

class _QuickImportCardState extends ConsumerState<QuickImportCard> {
  var _picking = false;

  Future<void> _paste() async {
    final confirmed = await showCommonDialog<String>(
      child: const _PasteDialog(),
    );
    // Opened from a button and closed from the dialog: whatever page comes next
    // comes in from the side, not out of the button.
    PressOrigin.take();
    final text = confirmed?.trim() ?? '';
    if (text.isNotEmpty && mounted) {
      await _review(TextImport(text));
    }
  }

  Future<void> _review(ImportSource source) async {
    // The page comes in from the side, as every page opened from a row does,
    // not out of the pill pressed: the keyboard closing moves that from under
    // it, and after a photo has been taken it is long gone.
    PressOrigin.take();
    await BaseNavigator.push<int>(context, ImportReviewPage(source: source));
  }

  Future<void> _pick({required bool camera}) async {
    if (_picking) {
      return;
    }
    setState(() => _picking = true);
    try {
      final uris = camera
          ? await Italiano.capturePhoto()
          : await Italiano.chooseImages();
      if (!mounted || uris.isEmpty) {
        return;
      }
      await _review(ImageImport(uris));
    } catch (error) {
      if (mounted) {
        showNotice(context, '无法选择照片：${italianoErrorText(error)}', error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(italianoProvider).snapshot;
    return DashboardCard(
      // More room above and below than a card takes by default, and taller
      // buttons: with one row in it the card was a thin strip under the day's.
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            title: '快捷导入',
            trailing: [
              if (snapshot != null)
                DashboardLabel(label: '词库 ${snapshot.words.length}'),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: PillButton(
                  glyph: AppGlyphs.camera,
                  label: '拍照',
                  style: PillButtonStyle.neutral,
                  expanded: true,
                  dense: true,
                  onPressed: _picking ? null : () => _pick(camera: true),
                ),
              ),
              Expanded(
                child: PillButton(
                  glyph: AppGlyphs.photos,
                  label: '相册',
                  style: PillButtonStyle.neutral,
                  expanded: true,
                  dense: true,
                  onPressed: _picking ? null : () => _pick(camera: false),
                ),
              ),
              Expanded(
                child: PillButton(
                  glyph: AppGlyphs.paste,
                  label: '粘贴',
                  style: PillButtonStyle.neutral,
                  expanded: true,
                  dense: true,
                  onPressed: _picking ? null : _paste,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The dialog the paste button opens: an empty text area to type into, or to
/// paste into when its paste button, or a long press in it, asks for the
/// clipboard. 识别 hands back what is in it, to be recognized at once;
/// cancelling or dismissing it hands back nothing.
class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    // 识别 waits for something to recognize.
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Puts what the clipboard holds where the cursor is, or in place of what
  /// is selected.
  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.isEmpty || !mounted) {
      return;
    }
    final value = _controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    _controller.value = TextEditingValue(
      text: value.text.replaceRange(selection.start, selection.end, text),
      selection: TextSelection.collapsed(offset: selection.start + text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final text = _controller.text.trim();
    return AlertDialog(
      title: '粘贴',
      hasFields: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: text.isEmpty
              ? null
              : () => Navigator.of(context).pop(_controller.text),
          child: const Text('识别'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            autocorrect: false,
            style: AppTextStyle.body
                .of(context)
                .copyWith(color: colorScheme.onSurface),
            decoration: InputDecoration(
              hintText: '粘贴或输入${Italiano.language.name}文字',
              hintStyle: AppTextStyle.body
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _pasteClipboard,
            icon: const GlyphIcon(AppGlyphs.paste, size: 18),
            label: const Text('粘贴剪贴板'),
          ),
        ],
      ),
    );
  }
}
