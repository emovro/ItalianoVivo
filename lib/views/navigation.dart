import 'package:juanjuan/enum/enum.dart';
import 'package:juanjuan/features/italiano/learn_page.dart';
import 'package:juanjuan/features/italiano/review_page.dart';
import 'package:juanjuan/features/italiano/settings_page.dart';
import 'package:juanjuan/features/italiano/vocabulary_page.dart';
import 'package:juanjuan/models/models.dart';
import 'package:juanjuan/ui/icons/app_glyphs.dart';

/// The four tabs, in the order the bar shows them.
final navigationItems = [
  NavigationItem(
    glyph: AppGlyphs.sparkle,
    label: PageLabel.learn,
    builder: (_) => const LearnPage(),
  ),
  NavigationItem(
    glyph: AppGlyphs.clock,
    label: PageLabel.review,
    builder: (_) => const ReviewPage(),
  ),
  NavigationItem(
    glyph: AppGlyphs.profiles,
    label: PageLabel.vocabulary,
    builder: (_) => const VocabularyPage(),
  ),
  NavigationItem(
    glyph: AppGlyphs.settings,
    label: PageLabel.italianoSettings,
    builder: (_) => const ItalianoSettingsPage(),
  ),
];
