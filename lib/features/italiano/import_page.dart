import 'package:juanjuan/features/italiano/quick_import_card.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';

/// Where words come in: the very card the Today page has, with every way in a
/// word typed, a text pasted, a photo taken or picked.
class ImportPage extends StatelessWidget {
  const ImportPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      title: '导入单词',
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          16,
          context.sectionsTopPadding + 16,
          16,
          20 + context.bottomInset,
        ),
        children: const [QuickImportCard()],
      ),
    );
  }
}
