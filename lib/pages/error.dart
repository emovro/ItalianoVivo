import 'dart:io';

import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart' show showNotice;
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

const _maxContentWidth = 720.0;

/// What the app opens on when it could not start: the error, to be copied,
/// and a way to clear the settings or to close.
class InitErrorApp extends StatelessWidget {
  const InitErrorApp({super.key, required this.error, required this.stack});

  final Object error;
  final StackTrace stack;

  ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: seededColorScheme(
      seedColor: const Color(defaultPrimaryColor),
      brightness: brightness,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return PrismApp(
      title: appName,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      localizationsDelegates: appLocalizationsDelegates,
      locale: appLocale,
      supportedLocales: const [appLocale],
      home: InitErrorScreen(error: error, stack: stack),
    );
  }
}

class InitErrorScreen extends StatefulWidget {
  const InitErrorScreen({super.key, required this.error, required this.stack});

  final Object error;
  final StackTrace stack;

  @override
  State<InitErrorScreen> createState() => _InitErrorScreenState();
}

class _InitErrorScreenState extends State<InitErrorScreen> {
  bool _clearing = false;

  Future<void> _copyDetails() async {
    await Clipboard.setData(
      ClipboardData(
        text:
            '=== ERROR ===\n${widget.error}\n\n'
            '=== STACK TRACE ===\n${widget.stack}',
      ),
    );
    if (mounted) {
      showNotice(context, '复制成功');
    }
  }

  Future<bool> _confirmClearData() async {
    final res = await showCommonDialog<bool>(
      context: context,
      child: Builder(
        builder: (context) {
          return AlertDialog(
            title: '清除设置',
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('确定'),
              ),
            ],
            child: Text('将清除主题等设置，随后关闭应用；学习数据和词库不受影响。'),
          );
        },
      ),
    );
    return res == true;
  }

  Future<void> _clearData() async {
    if (!await _confirmClearData() || !mounted) {
      return;
    }
    setState(() => _clearing = true);
    try {
      await Preferences.clear();
    } catch (error) {
      if (mounted) {
        setState(() => _clearing = false);
        showNotice(context, '清除设置失败：$error', error: true);
      }
      return;
    }
    exit(0);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Surface(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: _maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DecoratedBox(
                          decoration: ShapeDecoration(
                            color: colorScheme.errorContainer,
                            shape: AppShape.full,
                          ),
                          child: SizedBox.square(
                            dimension: 56,
                            child: Center(
                              child: GlyphIcon(
                                AppGlyphs.warning,
                                size: 28,
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          '启动失败',
                          style: AppTextStyle.title2.of(
                            context,
                            emphasized: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '卷卷的被窝启动时出错，无法继续运行。可以复制错误详情用于反馈；如果问题反复出现，清除设置后通常可以重新启动。',
                          style: AppTextStyle.subheadline
                              .of(context)
                              .copyWith(
                                color: colorScheme.onSurfaceVariant,
                                height: 1.6,
                              ),
                        ),
                        const SizedBox(height: 28),
                        _ErrorSection(
                          label: '错误详情',
                          text: widget.error.toString(),
                          backgroundColor: colorScheme.errorContainer,
                          style: AppTextStyle.subheadline
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onErrorContainer),
                        ),
                        const SizedBox(height: 20),
                        _ErrorSection(
                          label: '堆栈信息',
                          text: widget.stack.toString(),
                          backgroundColor: context.raisedSurfaceLevel.colorOf(
                            colorScheme,
                          ),
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontFamily: 'monospace',
                                height: 1.5,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _ErrorActionBar(
              children: [
                ElasticButton(
                  child: TextButton.icon(
                    onPressed: _clearing ? null : _clearData,
                    style: ButtonStyle.from(foregroundColor: colorScheme.error),
                    icon: const GlyphIcon(AppGlyphs.broom, size: 18),
                    label: Text('清除设置'),
                  ),
                ),
                ElasticButton(
                  child: OutlinedButton.icon(
                    onPressed: _copyDetails,
                    icon: const GlyphIcon(Glyphs.copy, size: 18),
                    label: Text('复制'),
                  ),
                ),
                ElasticButton(
                  child: FilledButton(
                    onPressed: _clearing ? null : () => exit(0),
                    child: Text('退出'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorSection extends StatelessWidget {
  const _ErrorSection({
    required this.label,
    required this.text,
    required this.backgroundColor,
    required this.style,
  });

  final String label;
  final String text;
  final Color backgroundColor;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: AppTextStyle.subheadline.of(context, emphasized: true),
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: ShapeDecoration(
            color: backgroundColor,
            shape: AppShape.xl,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(text, style: style),
          ),
        ),
      ],
    );
  }
}

class _ErrorActionBar extends StatelessWidget {
  const _ErrorActionBar({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SurfaceLevel.page.colorOf(context.colorScheme),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowSpacing: 8,
                overflowAlignment: OverflowBarAlignment.end,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
