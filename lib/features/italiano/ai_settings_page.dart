import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/model_picker_page.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AiSettingsPage extends ConsumerStatefulWidget {
  const AiSettingsPage({super.key});

  @override
  ConsumerState<AiSettingsPage> createState() => _AiSettingsPageState();
}

class _AiSettingsPageState extends ConsumerState<AiSettingsPage> {
  static const _customModelKey = '@customModel';
  static const _customBaseUrlKey = '@customBaseUrl';

  final _apiKeyController = TextEditingController();
  final _keys = <String, String>{};
  var _initialized = false;
  var _testing = false;
  var _model = 'deepseek-flash';
  var _baseUrl = 'https://api.deepseek.com';
  var _customModel = '';
  var _customBaseUrl = 'https://api.deepseek.com';

  @override
  void initState() {
    super.initState();
    ref.listenManual(italianoProvider, (previous, next) {
      final snapshot = next.snapshot;
      if (snapshot != null) {
        _seedAi(snapshot);
      }
    }, fireImmediately: true);
    Future.microtask(() => ref.read(italianoProvider.notifier).load());
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  void _seedAi(AppSnapshot snapshot) {
    if (_initialized) {
      return;
    }
    _initialized = true;
    final ai = snapshot.aiSettings;
    // As the data layer cleans them: every field there, the model and the
    // address never empty.
    _model = ai['model'] as String;
    _baseUrl = ai['baseUrl'] as String;
    _apiKeyController.text = ai['apiKey'] as String;
    _keys
      ..clear()
      ..addAll(ai['apiKeysByModel'] as Map<String, String>);
    _customModel = _keys[_customModelKey] ?? '';
    _customBaseUrl = _keys[_customBaseUrlKey] ?? _customBaseUrl;
    if (recommendedModelFor(_model) == null) {
      _customModel = _model;
      _customBaseUrl = _baseUrl;
    }
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {});
        }
      });
    }
  }

  String get _modelLabel => aiModelLabel(_model);

  /// The key as a hint of which one is saved, never the whole secret.
  String get _apiKeyLabel {
    final key = _apiKeyController.text.trim();
    if (key.isEmpty) {
      return '未设置';
    }
    if (key.length <= 8) {
      return '••••••';
    }
    return '${key.substring(0, 3)}••••${key.substring(key.length - 4)}';
  }

  Map<String, dynamic> _aiSettings() {
    final key = _apiKeyController.text.trim();
    return {
      'model': _model,
      'baseUrl': _baseUrl,
      'apiKey': key,
      'apiKeysByModel': {
        ..._keys,
        _model: key,
        _customModelKey: _customModel,
        _customBaseUrlKey: _customBaseUrl,
      },
    };
  }

  Future<void> _saveAi() async {
    try {
      await ref.read(italianoProvider.notifier).saveAiSettings(_aiSettings());
    } catch (error) {
      if (mounted) showNotice(context, italianoErrorText(error), error: true);
    }
  }

  Future<void> _pickModel() async {
    final result = await BaseNavigator.push<AiModelOption>(
      context,
      ModelPickerPage(
        selectedModel: _model,
        customModel: _customModel,
        customBaseUrl: _customBaseUrl,
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    if (result.custom) {
      _customModel = result.id;
      _customBaseUrl = result.baseUrl;
    }
    if (result.id == _model && result.baseUrl == _baseUrl) {
      return;
    }
    _keys[_model] = _apiKeyController.text.trim();
    setState(() {
      _model = result.id;
      _baseUrl = result.baseUrl;
      _apiKeyController.text = _keys[_model] ?? '';
    });
    await _saveAi();
  }

  Future<void> _testAi() async {
    if (_testing) {
      return;
    }
    final settings = _aiSettings();
    setState(() => _testing = true);
    String? result;
    String? failure;
    try {
      await ref.read(italianoProvider.notifier).saveAiSettings(settings);
      result = await Italiano.testAiConnection(settings);
    } catch (error) {
      failure = italianoErrorText(error);
    }
    if (!mounted) {
      return;
    }
    setState(() => _testing = false);
    // A pass needs no answer; a failure has a reason to read.
    if (failure == null) {
      showNotice(context, result ?? '连接成功');
    } else {
      await showAlert(
        title: '连接失败',
        message: TextSpan(text: failure),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(italianoProvider).snapshot;
    final colorScheme = context.colorScheme;
    return Scaffold(
      title: 'AI 模型',
      body: snapshot == null
          ? const Center(child: ActivityIndicator.page())
          : ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                context.sectionsTopPadding,
                16,
                20 + context.bottomInset,
              ),
              children: [
                generateSection(
                  items: [
                    ListItem(
                      title: const Text('模型'),
                      subtitle: Text(_modelLabel),
                      trailing: GlyphIcon(
                        AppGlyphs.chevronForward,
                        size: 20,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      onTap: _pickModel,
                    ),
                    ListItem.input(
                      title: const Text('API Key'),
                      subtitle: Text(_apiKeyLabel),
                      trailing: GlyphIcon(
                        AppGlyphs.chevronForward,
                        size: 20,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      dialogTitle: 'API Key',
                      value: _apiKeyController.text,
                      maxLength: 200,
                      onChanged: (value) {
                        setState(() => _apiKeyController.text = value);
                        _saveAi();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: PillButton(
                    label: _testing ? '测试中…' : '测试',
                    onPressed: _testing ? null : _testAi,
                  ),
                ),
              ],
            ),
    );
  }
}
