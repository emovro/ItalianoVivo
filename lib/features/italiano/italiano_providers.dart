import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The latest snapshot, and the last error, which the settings page shows.
class ItalianoState {
  const ItalianoState({this.snapshot, this.error});

  final AppSnapshot? snapshot;
  final String? error;
}

class ItalianoNotifier extends Notifier<ItalianoState> {
  @override
  ItalianoState build() => const ItalianoState();

  /// Runs [action], then shows the snapshot as it stands, or the error it
  /// threw, and gives what it gave: null when it failed. The snapshot it
  /// shows already, with no error to clear, changes nothing, so no page
  /// rebuilds in the middle of whatever is moving.
  Future<T?> _run<T>(Future<T> Function() action) async {
    try {
      return await _throwing(action);
    } catch (error) {
      state = ItalianoState(
        snapshot: Italiano.snapshot ?? state.snapshot,
        error: italianoErrorText(error),
      );
      return null;
    }
  }

  /// Runs [action] for a page that answers its failure itself.
  Future<T> _throwing<T>(Future<T> Function() action) async {
    final result = await action();
    final snapshot = Italiano.snapshot;
    if (!identical(snapshot, state.snapshot) || state.error != null) {
      state = ItalianoState(snapshot: snapshot);
    }
    return result;
  }

  Future<void> load() => _run(Italiano.load);

  /// Makes [language] the one learned: every page shows its data from then on.
  Future<void> setLanguage(Language language) =>
      _run(() => Italiano.setLanguage(language));

  Future<List<int>> startSession({int extra = 0}) async =>
      await _run(() => Italiano.sessionIds(extra: extra)) ?? const [];

  Future<bool> rateWord({required int id, required bool known}) async =>
      await _run(() => Italiano.rateWord(id: id, known: known)) != null;

  /// Takes back the last answer [id] was given.
  Future<bool> undoRating(int id) async =>
      await _run(() => Italiano.undoRating(id)) != null;

  Future<void> saveWord(Map<String, dynamic> word) =>
      _throwing(() => Italiano.saveWord(word));

  Future<void> saveAiSettings(Map<String, dynamic> settings) =>
      _throwing(() => Italiano.saveAiSettings(settings));

  Future<void> setDailyGoal(int value) =>
      _run(() => Italiano.setDailyGoal(value));

  Future<void> setAudioRate(double value) =>
      _run(() => Italiano.setAudioRate(value));

  Future<bool> resetProgress() async =>
      await _run(Italiano.resetProgress) != null;

  /// Whether a backup was picked and read in.
  Future<bool> importBackup() async =>
      await _run(Italiano.importBackup) != null;

  /// Whether the backup was saved where the user chose.
  Future<bool> exportBackup() async =>
      await _run(Italiano.exportBackup) ?? false;

  Future<bool> deleteBatch(String batchId) async =>
      await _run(() => Italiano.deleteBatch(batchId)) != null;

  Future<bool> exportBatchCsv(String batchId) async =>
      await _run(() => Italiano.exportBatchCsv(batchId)) ?? false;

  /// Writes the picked words into the library and gives their ids. A failure
  /// is thrown to the page that picked them.
  Future<List<int>> importNoteWords(List<Map<String, dynamic>> words) =>
      _throwing(() => Italiano.importWords(words));

  /// The AI's marking of a sentence; the words written wrong come first in
  /// the practice after it.
  Future<Map<String, dynamic>> checkSentence(int id, String sentence) =>
      _throwing(() => Italiano.checkSentence(id, sentence));

  void clearError() => state = ItalianoState(snapshot: state.snapshot);
}

final italianoProvider = NotifierProvider<ItalianoNotifier, ItalianoState>(
  ItalianoNotifier.new,
);
