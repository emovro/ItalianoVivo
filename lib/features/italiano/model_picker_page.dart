import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';

/// A model the AI can be pointed at: its id and the address it answers at.
/// lib/data/ai.dart asks Claude through Anthropic's own API and every other
/// model through the OpenAI-compatible one.
class AiModelOption {
  const AiModelOption({
    required this.id,
    required this.label,
    required this.baseUrl,
    this.custom = false,
  });

  final String id;
  final String label;
  final String baseUrl;
  final bool custom;
}

/// Each of these reads photos too, which the photo import needs.
const recommendedAiModels = <AiModelOption>[
  AiModelOption(
    id: 'deepseek-flash',
    label: 'DeepSeek Flash',
    baseUrl: 'https://api.deepseek.com',
  ),
  AiModelOption(
    id: 'claude-opus-5-5',
    label: 'Claude Opus 5.5',
    baseUrl: 'https://api.anthropic.com',
  ),
  AiModelOption(
    id: 'gpt-6-luna',
    label: 'OpenAI GPT-6 Luna',
    baseUrl: 'https://api.openai.com/v1',
  ),
  AiModelOption(
    id: 'qwen4-max',
    label: '通义千问 4 Max',
    baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
  ),
  AiModelOption(
    id: 'glm-5.3-flash',
    label: '智谱 GLM-5.3 Flash',
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
  ),
];

AiModelOption? recommendedModelFor(String id) =>
    recommendedAiModels.where((option) => option.id == id).firstOrNull;

String aiModelLabel(String id) =>
    recommendedModelFor(id)?.label ?? (id.isEmpty ? '选择模型' : id);

class ModelPickerPage extends StatelessWidget {
  const ModelPickerPage({
    super.key,
    required this.selectedModel,
    required this.customModel,
    required this.customBaseUrl,
  });

  final String selectedModel;
  final String customModel;
  final String customBaseUrl;

  Future<void> _openCustom(BuildContext context) async {
    final result = await BaseNavigator.push<AiModelOption>(
      context,
      CustomModelPage(initialModel: customModel, initialBaseUrl: customBaseUrl),
    );
    if (result != null && context.mounted) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final customSelected =
        recommendedModelFor(selectedModel) == null && selectedModel.isNotEmpty;
    return Scaffold(
      title: '选择模型',
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          context.sectionsTopPadding,
          16,
          20 + context.bottomInset,
        ),
        children: [
          const SizedBox(height: 16),
          generateGroup([
            for (final option in recommendedAiModels)
              ListItem(
                title: Text(option.label),
                trailing: option.id == selectedModel
                    ? GlyphIcon(
                        Glyphs.check,
                        size: 20,
                        color: colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(context).pop(option),
              ),
          ]),
          const SizedBox(height: 16),
          generateGroup([
            ListItem(
              title: const Text('自定义'),
              subtitle: customSelected ? Text(selectedModel) : null,
              trailing: GlyphIcon(
                AppGlyphs.chevronForward,
                size: 20,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => _openCustom(context),
            ),
          ]),
        ],
      ),
    );
  }
}

class CustomModelPage extends StatefulWidget {
  const CustomModelPage({
    super.key,
    required this.initialModel,
    required this.initialBaseUrl,
  });

  final String initialModel;
  final String initialBaseUrl;

  @override
  State<CustomModelPage> createState() => _CustomModelPageState();
}

class _CustomModelPageState extends State<CustomModelPage> {
  late final _modelController = TextEditingController(
    text: widget.initialModel,
  );
  late final _baseUrlController = TextEditingController(
    text: widget.initialBaseUrl,
  );

  @override
  void dispose() {
    _modelController.dispose();
    _baseUrlController.dispose();
    super.dispose();
  }

  void _save() {
    final model = _modelController.text.trim();
    if (model.isEmpty) {
      return;
    }
    final baseUrl = _baseUrlController.text.trim();
    Navigator.of(context).pop(
      AiModelOption(
        id: model,
        label: model,
        baseUrl: baseUrl.isEmpty ? 'https://api.deepseek.com' : baseUrl,
        custom: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      title: '自定义模型',
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          context.sectionsTopPadding,
          16,
          20 + context.bottomInset,
        ),
        children: [
          generateSection(
            items: [
              ListItem.input(
                leading: GlyphIcon(AppGlyphs.sparkle),
                title: const Text('模型'),
                subtitle: _modelController.text.isEmpty
                    ? null
                    : Text(_modelController.text),
                dialogTitle: '模型',
                value: _modelController.text,
                onChanged: (value) =>
                    setState(() => _modelController.text = value),
              ),
            ],
          ),
          generateSection(
            items: [
              ListItem.input(
                leading: GlyphIcon(AppGlyphs.link),
                title: const Text('API 地址'),
                subtitle: _baseUrlController.text.isEmpty
                    ? null
                    : Text(_baseUrlController.text),
                dialogTitle: 'API 地址',
                value: _baseUrlController.text,
                keyboardType: TextInputType.url,
                onChanged: (value) =>
                    setState(() => _baseUrlController.text = value),
              ),
            ],
          ),
          generateSection(
            items: [
              ListItem(
                leading: GlyphIcon(Glyphs.check),
                title: const Text('保存'),
                onTap: _modelController.text.trim().isEmpty ? null : _save,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
