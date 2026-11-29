/// The app's data and everything it does with it, the same on Android and
/// iOS: for each language taught, the library, the progress through it, the
/// AI and the practice. Only what the phone itself must do goes over the
/// channel in device.dart.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data' show BytesBuilder;

import 'package:collection/collection.dart' show MapEquality;
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

part 'ai.dart';
part 'device.dart';
part 'languages.dart';
part 'memory.dart';
part 'prompts.dart';
part 'study.dart';

const _maxBackupBytes = 5 * 1024 * 1024;
const _maxConfusableWords = 400;
const _maxRatingUndo = 100;

/// A failure in words the app shows as they are. [needsSettings]: the AI
/// settings are what to put right (no key, a key refused, a model or an
/// address that is not there).
class AppException implements Exception {
  const AppException(this.message, {this.needsSettings = false});

  final String message;
  final bool needsSettings;

  @override
  String toString() => message;
}

/// [map] with [key] set to [value], or taken out when [value] is null.
Map<String, dynamic> _replaced(
  Map<String, dynamic> map,
  String key,
  Object? value,
) {
  final next = {...map};
  if (value == null) {
    next.remove(key);
  } else {
    next[key] = value;
  }
  return next;
}

String? _statusOf(Object? entry) => switch (entry) {
  {'status': final String status}
      when status == 'known' || status == 'learning' =>
    status,
  _ => null,
};

/// Everything the pages show, as it stands. Never changed, only replaced, so
/// a page rebuilds exactly when something it shows did.
class AppSnapshot {
  factory AppSnapshot({
    required Language language,
    required List<Map<String, dynamic>> words,
    required Map<String, dynamic> progress,
    required Map<String, dynamic> history,
    required Map<String, dynamic> settings,
    required Map<String, dynamic> aiSettings,
    required int streak,
    String? lastStudyDate,
    Map<int, int> sentenceMisses = const {},
  }) {
    var known = 0;
    var learning = 0;
    for (final word in words) {
      switch (_statusOf(progress['${word['id']}'])) {
        case 'known':
          known++;
        case 'learning':
          learning++;
      }
    }
    return AppSnapshot._(
      language: language,
      words: words,
      progress: progress,
      history: history,
      settings: settings,
      aiSettings: aiSettings,
      streak: streak,
      lastStudyDate: lastStudyDate,
      sentenceMisses: sentenceMisses,
      wordById: {for (final word in words) word['id'] as int: word},
      knownCount: known,
      learningCount: learning,
    );
  }

  const AppSnapshot._({
    required this.language,
    required this.words,
    required this.progress,
    required this.history,
    required this.settings,
    required this.aiSettings,
    required this.streak,
    required this.lastStudyDate,
    required this.sentenceMisses,
    required this.wordById,
    required this.knownCount,
    required this.learningCount,
  });

  /// The language this is the data of.
  final Language language;
  final List<Map<String, dynamic>> words;
  final Map<String, dynamic> progress;
  final Map<String, dynamic> history;
  final Map<String, dynamic> settings;
  final Map<String, dynamic> aiSettings;
  final int streak;
  final String? lastStudyDate;

  /// The words a sentence was last written wrong with, and when, in ms since
  /// the epoch: the sentence practice offers them first, until a sentence
  /// with each comes out right.
  final Map<int, int> sentenceMisses;
  final Map<int, Map<String, dynamic>> wordById;
  final int knownCount, learningCount;

  int get freshCount => words.length - knownCount - learningCount;

  Map<String, dynamic>? wordForId(int id) => wordById[id];

  int get _nextWordId => wordById.keys
      .followedBy(sentenceMisses.keys)
      .fold(
        max(_customIdBase, _int(settings['nextWordId'])),
        (next, id) => max(next, id + 1),
      );

  int get dailyGoal => (settings['dailyGoal'] as num?)?.toInt() ?? 20;
  double get audioRate => (settings['audioRate'] as num?)?.toDouble() ?? 1.0;

  String get todayKey => _today();

  Map<String, dynamic> get todayEntry => _map(history[todayKey]);

  int get newToday => (todayEntry['newWords'] as num?)?.toInt() ?? 0;
  int get reviewedToday => (todayEntry['reviewed'] as num?)?.toInt() ?? 0;

  AppSnapshot _copyWith({
    Map<String, dynamic>? settings,
    Map<String, dynamic>? aiSettings,
    Map<int, int>? sentenceMisses,
  }) => AppSnapshot._(
    language: language,
    words: words,
    progress: progress,
    history: history,
    settings: settings ?? this.settings,
    aiSettings: aiSettings ?? this.aiSettings,
    streak: streak,
    lastStudyDate: lastStudyDate,
    sentenceMisses: sentenceMisses ?? this.sentenceMisses,
    wordById: wordById,
    knownCount: knownCount,
    learningCount: learningCount,
  );

  /// One word's progress and one day's counts replaced (null takes them
  /// out); the counts are moved rather than counted again, which over the
  /// whole library on every swipe made big decks stutter.
  AppSnapshot _withRating({
    required int id,
    required Object? progressEntry,
    required String dayKey,
    required Object? dayEntry,
    required int streak,
    required String? lastStudyDate,
  }) {
    final key = '$id';
    var known = knownCount;
    var learning = learningCount;
    if (wordById.containsKey(id)) {
      switch (_statusOf(progress[key])) {
        case 'known':
          known--;
        case 'learning':
          learning--;
      }
      switch (_statusOf(progressEntry)) {
        case 'known':
          known++;
        case 'learning':
          learning++;
      }
    }
    return AppSnapshot._(
      language: language,
      words: words,
      progress: _replaced(progress, key, progressEntry),
      history: _replaced(history, dayKey, dayEntry),
      settings: settings,
      aiSettings: aiSettings,
      streak: streak,
      lastStudyDate: lastStudyDate,
      sentenceMisses: sentenceMisses,
      wordById: wordById,
      knownCount: known,
      learningCount: learning,
    );
  }

  /// This snapshot with other words, or with its progress taken back to none.
  AppSnapshot _rebuilt({
    List<Map<String, dynamic>>? words,
    Map<String, dynamic>? progress,
    Map<String, dynamic>? history,
    bool reset = false,
  }) => AppSnapshot(
    language: language,
    words: words ?? this.words,
    progress: progress ?? this.progress,
    history: history ?? this.history,
    settings: settings,
    aiSettings: aiSettings,
    streak: reset ? 0 : streak,
    lastStudyDate: reset ? null : lastStudyDate,
    sentenceMisses: sentenceMisses,
  );
}

/// What one rating replaced, so a card taken back takes its answer with it.
typedef _Undo = ({
  int id,
  Object? progress,
  String dayKey,
  Object? day,
  int streak,
  String? lastStudyDate,
});

/// The app's data, loaded once and changed only through here: each change
/// replaces the snapshot at once and is saved behind it. Each language has
/// data of its own; the one being learned is picked first, and can be changed.
abstract final class Italiano {
  static AppSnapshot? _snapshot;
  static final _openings = <Language, Future<AppSnapshot>>{};
  static _Store? _store;
  static final _stores = <Language, _Store>{};
  static final _languageFile = _JsonFile('language.json');
  static final _undo = <_Undo>[];
  static Future<void> _changes = Future.value();

  static _Store _storeFor(Language language) =>
      _stores.putIfAbsent(language, () => _Store(language));

  static Future<T> _change<T>(Future<T> Function() action) {
    final result = _changes.then((_) => action());
    _changes = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// The snapshot as it stands; null until [load] has run.
  static AppSnapshot? get snapshot => _snapshot;

  /// The language being learned; Italian until another is picked in settings.
  static Language get language => _store?.language ?? Language.italian;

  /// Takes up the language picked in settings before. With none saved, as on
  /// a new install, it is Italian.
  static Future<void> restoreLanguage() async {
    if (_store != null) {
      return;
    }
    final saved = _str(_map(await _languageFile.read())['code']);
    _store ??= _storeFor(Language.of(saved));
  }

  /// Makes [language] the one being learned, and gives its data.
  static Future<AppSnapshot> setLanguage(Language language) =>
      _change(() async {
        if (_store?.language != language) {
          final store = _storeFor(language);
          final next = await _readStore(store);
          await _languageFile.write({'code': language.code});
          _store = store;
          _snapshot = next;
          _undo.clear();
        }
        return load();
      });

  static Future<AppSnapshot> load() async {
    while (true) {
      if (_snapshot case final snapshot?) {
        return snapshot;
      }
      final store = _store ??= _storeFor(Language.italian);
      final snapshot = await _readStore(store);
      if (identical(store, _store)) {
        return _snapshot ??= snapshot;
      }
    }
  }

  static Future<AppSnapshot> _readStore(_Store store) async {
    final opening = _openings.putIfAbsent(store.language, () => _open(store));
    try {
      return await opening;
    } finally {
      if (identical(_openings[store.language], opening)) {
        _openings.remove(store.language);
      }
    }
  }

  static Future<AppSnapshot> _open(_Store store) async {
    var study = await store.study.read();
    var words = await store.words.read();
    if ((study == null || words == null) &&
        store.language == Language.italian) {
      // The first start since the data moved here from the Android app's own
      // store: copied over once and left where it was.
      final legacy = await _legacyData();
      if (study == null) {
        await _Confusables.adopt(store, legacy['confusables']);
        await _Practice.adopt(store, legacy['practice']);
      }
      if (words == null) {
        words = _libraryOf(_decode(legacy['words']));
        await store.words.write(words);
      }
      if (study == null) {
        study = _map(_decode(legacy['study']));
        await store.study.write(study);
      }
    }
    final aiSettings = await _readAiSettings();
    final sentenceMisses = await _Practice.sentenceMisses(store);
    return _snapshotOf(
      language: store.language,
      study: _map(study),
      words: _libraryOf(words),
      aiSettings: aiSettings,
      sentenceMisses: sentenceMisses,
    );
  }

  /// Publishes [next] after its changed files have been saved.
  static Future<AppSnapshot> _commit(AppSnapshot next) async {
    final store = _store!;
    final previous = _snapshot!;
    final oldStudy = _studyJson(previous);
    final study = _studyJson(next);
    final studyChanged = !const MapEquality<String, Object?>().equals(
      oldStudy,
      study,
    );
    if (studyChanged) await store.study.write(study);
    if (!identical(previous.words, next.words)) {
      try {
        await store.words.write(next.words);
      } on FileSystemException {
        if (studyChanged) await store.study.write(oldStudy);
        rethrow;
      }
    }
    return _snapshot = next;
  }

  /// The new words for a study session: what is left of the day's goal, or,
  /// with [extra], that many more once it is met.
  static Future<List<int>> sessionIds({int extra = 0}) async {
    await load();
    return _newWordIds(_snapshot!, extra);
  }

  static Future<AppSnapshot> rateWord({required int id, required bool known}) =>
      _change(() async {
        await load();
        final now = _snapshot!;
        if (now.wordForId(id) == null) {
          throw const AppException('单词不存在');
        }
        final key = '$id';
        final today = _today();
        final undo = (
          id: id,
          progress: now.progress[key],
          dayKey: today,
          day: now.history[today],
          streak: now.streak,
          lastStudyDate: now.lastStudyDate,
        );
        final old = _progressOf(now.progress[key]);
        final day = _entryOf(now.history[today]);
        final counted = old['status'] == 'new' ? 'newWords' : 'reviewed';
        final rated = await _commit(
          now._withRating(
            id: id,
            progressEntry: _rated(old, known: known),
            dayKey: today,
            dayEntry: {
              ...day,
              counted: (day[counted] as int) + 1,
              'wordIds': {...day['wordIds'] as List<int>, id}.toList(),
            },
            streak: _streakAfterStudy(now.streak, now.lastStudyDate),
            lastStudyDate: today,
          ),
        );
        _undo.add(undo);
        if (_undo.length > _maxRatingUndo) _undo.removeAt(0);
        return rated;
      });

  /// Takes back the last answer [id] was given: its progress, that day's
  /// counts and the streak go back to what they were.
  static Future<AppSnapshot> undoRating(int id) => _change(() async {
    await load();
    if (_undo.lastOrNull?.id != id) {
      throw const AppException('这个词没有可以撤回的回答');
    }
    final undo = _undo.last;
    final next = await _commit(
      _snapshot!._withRating(
        id: id,
        progressEntry: undo.progress,
        dayKey: undo.dayKey,
        dayEntry: undo.day,
        streak: undo.streak,
        lastStudyDate: undo.lastStudyDate,
      ),
    );
    _undo.removeLast();
    return next;
  });

  static Future<AppSnapshot> setDailyGoal(int value) =>
      _setSetting('dailyGoal', value.clamp(1, 200));

  static Future<AppSnapshot> setAudioRate(double value) =>
      _setSetting('audioRate', value.clamp(0.5, 1.5));

  static Future<AppSnapshot> _setSetting(String key, Object value) =>
      _change(() async {
        await load();
        final now = _snapshot!;
        return _commit(now._copyWith(settings: {...now.settings, key: value}));
      });

  /// Clears the progress and its history; the words, the daily goal and the
  /// audio rate stay.
  static Future<AppSnapshot> resetProgress() => _change(() async {
    await load();
    final next = await _commit(
      _snapshot!._rebuilt(progress: const {}, history: const {}, reset: true),
    );
    _undo.clear();
    return next;
  });

  static Future<AppSnapshot> saveAiSettings(Map<String, dynamic> raw) =>
      _change(() async {
        await load();
        final settings = _cleanAiSettings(raw);
        await _writeAiSettings(settings);
        return _commit(_snapshot!._copyWith(aiSettings: settings));
      });

  static Future<String> testAiConnection(Map<String, dynamic> settings) =>
      _Ai(_cleanAiSettings(settings), language).testConnection();

  /// A word of the library edited.
  static Future<AppSnapshot> saveWord(Map<String, dynamic> raw) =>
      _change(() async {
        final word = _cleanWord(raw);
        final id = word['id'] as int;
        if ((word['italian'] as String).isEmpty) {
          throw AppException('${language.name}不能为空');
        }
        if ((word['chinese'] as String).isEmpty) {
          throw const AppException('中文释义不能为空');
        }
        await load();
        final now = _snapshot!;
        if (!now.wordById.containsKey(id)) {
          throw const AppException('单词不存在');
        }
        return _commit(
          now._rebuilt(
            words: [
              for (final other in now.words) other['id'] == id ? word : other,
            ],
          ),
        );
      });

  /// Adds the picked [notes] to the library as one batch, newest first, and
  /// gives their ids. A word already there, or picked twice, goes in once.
  static Future<List<int>> importWords(List<Map<String, dynamic>> notes) =>
      _change(() async {
        await load();
        final now = _snapshot!;
        final taken = {
          for (final word in now.words)
            _lookupKey(_str(word['italian']), now.language),
        };
        final importedAt = _now();
        final batchId =
            'note-${importedAt.toRadixString(36)}-'
            '${Random().nextInt(1 << 30).toRadixString(36)}';
        var next = now._nextWordId;
        final added = <Map<String, dynamic>>[];
        for (final note in notes) {
          final word = _wordFromNote(
            note,
            id: next,
            batchId: batchId,
            importedAt: importedAt,
          );
          final key = _lookupKey(word['italian'] as String, now.language);
          if ((word['chinese'] as String).isEmpty ||
              key.isEmpty ||
              !taken.add(key)) {
            continue;
          }
          added.add(word);
          next++;
        }
        if (added.isEmpty) {
          throw const AppException('没有可收录的单词');
        }
        await _commit(now._rebuilt(words: [...added, ...now.words]));
        return [for (final word in added) word['id'] as int];
      });

  /// Takes a batch of imported words out of the library, and their progress.
  static Future<AppSnapshot> deleteBatch(String batchId) => _change(() async {
    await load();
    final now = _snapshot!;
    final gone = {
      for (final word in now.words)
        if (word['batchId'] == batchId) word['id'] as int,
    };
    if (gone.isEmpty) return now;
    final next = await _commit(
      now
          ._rebuilt(
            words: [
              for (final word in now.words)
                if (!gone.contains(word['id'])) word,
            ],
            progress: {
              for (final MapEntry(:key, :value) in now.progress.entries)
                if (!gone.contains(int.tryParse(key))) key: value,
            },
            history: {
              for (final MapEntry(:key, :value) in now.history.entries)
                key: {
                  ..._map(value),
                  'wordIds': [
                    for (final id in _entryOf(value)['wordIds'] as List<int>)
                      if (!gone.contains(id)) id,
                  ],
                },
            },
          )
          ._copyWith(
            settings: {...now.settings, 'nextWordId': now._nextWordId},
          ),
    );
    _undo.clear();
    return next;
  });

  static Future<bool> exportBackup() async {
    final snapshot = await load();
    return _saveText(
      'juanjuan-${snapshot.language.code}-backup-${_today()}.json',
      _backupOf(snapshot),
      'application/json',
    );
  }

  /// Replaces the progress, and the words when the backup holds them, with a
  /// backup of the language being learned that the user picks; null when they
  /// pick none.
  static Future<AppSnapshot?> importBackup() async {
    final text = await _openBackup();
    if (text == null) {
      return null;
    }
    final backup = _backupFrom(text);
    if (backup == null) {
      throw const AppException('备份无效');
    }
    return _change(() async {
      final now = await load();
      if (backup.language != now.language.code) {
        final name = Language.all
            .where((language) => language.code == backup.language)
            .firstOrNull
            ?.name;
        throw AppException(
          name == null
              ? '这份备份不是${now.language.name}的'
              : '这是$name的备份，先在设置里把学习语言换成$name再导入',
        );
      }
      final restored = _snapshotOf(
        language: now.language,
        study: backup.study,
        words: backup.words ?? now.words,
        aiSettings: now.aiSettings,
        sentenceMisses: now.sentenceMisses,
      );
      final next = await _commit(
        restored._copyWith(
          settings: {
            ...restored.settings,
            'nextWordId': max(restored._nextWordId, now._nextWordId),
          },
        ),
      );
      _undo.clear();
      return next;
    });
  }

  static Future<bool> exportBatchCsv(String batchId) async {
    await load();
    final words = [
      for (final word in _snapshot!.words)
        if (word['batchId'] == batchId) word,
    ];
    if (words.isEmpty) {
      throw const AppException('该批次没有单词');
    }
    return _saveText(
      'juanjuan-${language.code}-batch.csv',
      _csvOf(words),
      'text/csv',
    );
  }

  static Future<List<String>> chooseImages() => _pickPhotos(camera: false);

  static Future<List<String>> capturePhoto() => _pickPhotos(camera: true);

  /// A picked photo as it is sent to the AI, for its preview.
  static Future<Uint8List> imagePreview(String path) => _preparedJpeg(path);

  /// The words the AI reads off the photos at [paths], two at a time; a word
  /// on two photos is listed once.
  static Future<Map<String, dynamic>> analyzeImages(List<String> paths) async {
    if (paths.isEmpty) {
      throw const AppException('请先选择照片');
    }
    final now = await load();
    final ai = _Ai(now.aiSettings, now.language);
    if (!ai.configured) {
      throw const AppException('请先在设置中填写 API Key', needsSettings: true);
    }
    final pages = <Map<String, dynamic>>[];
    for (var i = 0; i < paths.length; i += 2) {
      pages.addAll(
        await Future.wait([
          for (final path in paths.skip(i).take(2)) _readPhoto(ai, path),
        ]),
      );
    }
    final seen = <String>{};
    return _withExisting(now, {
      'words': [
        for (final page in pages)
          for (final word in _maps(page['words']))
            if (seen.add(_lookupKey(_str(word['italian']), ai.language))) word,
      ],
      'unreadable': [
        for (final page in pages)
          if (_str(page['unreadable']).trim().isNotEmpty)
            _str(page['unreadable']),
      ].join('\n'),
    });
  }

  static Future<Map<String, dynamic>> _readPhoto(_Ai ai, String path) async {
    final jpeg = await _preparedJpeg(path);
    return _NoteCache.readOrAnalyze(ai, jpeg, () => ai.analyzeNote(jpeg));
  }

  /// The words the AI reads in a pasted note.
  static Future<Map<String, dynamic>> analyzeText(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) {
      throw AppException('请输入${language.name}文本');
    }
    if (text.length > _maxNoteChars) {
      throw const AppException('文本超过 20,000 字');
    }
    final now = await load();
    final ai = _Ai(now.aiSettings, now.language);
    final analysis = await _NoteCache.readOrAnalyze(
      ai,
      utf8.encode(text),
      () => ai.analyzeText(text),
    );
    return _withExisting(now, analysis);
  }

  /// [analysis] with each word marked when the library already has it, so
  /// the page leaves it unticked. Worked out here each time, never cached.
  static Map<String, dynamic> _withExisting(
    AppSnapshot original,
    Map<String, dynamic> analysis,
  ) {
    final current = _snapshot;
    final now = current?.language == original.language ? current! : original;
    final known = {
      for (final word in now.words)
        _lookupKey(_str(word['italian']), now.language),
    };
    bool existing(Map<String, dynamic> word) {
      final key = _lookupKey(_str(word['italian']), now.language);
      return key.isNotEmpty && known.contains(key);
    }

    return {
      ...analysis,
      'words': [
        for (final word in _maps(analysis['words']))
          {...word, 'existing': existing(word)},
      ],
    };
  }

  /// The AI's explanation of the word [id] for this learner, kept so the
  /// same word is not paid for twice.
  static Future<Map<String, dynamic>> explainWord(int id) async {
    final now = await load();
    final store = _storeFor(now.language);
    final word = now.wordForId(id) ?? (throw const AppException('单词不存在'));
    final learner = _learnerOf(now);
    final ai = _Ai(now.aiSettings, now.language);
    final key = _Explanations.keyOf(word, learner.level, ai.baseUrl, ai.model);
    if (await _Explanations.get(store, key) case final kept?) {
      return kept;
    }
    final progress = now.progress['$id'];
    final explanation = await ai.explainWord(
      word,
      progress == null ? null : _progressOf(progress),
      learner.summary,
      _relatedWords(word, now),
    );
    await _Explanations.put(store, key, explanation);
    return explanation;
  }

  /// The AI's marking of [sentence], written with the word [id]. A word
  /// written wrong comes first in the practice until it comes out right.
  static Future<Map<String, dynamic>> checkSentence(
    int id,
    String sentence,
  ) async {
    final text = sentence.trim();
    if (text.isEmpty) {
      throw const AppException('请先写一个句子');
    }
    final now = await load();
    final store = _storeFor(now.language);
    final word = now.wordForId(id) ?? (throw const AppException('单词不存在'));
    final check = await _Ai(
      now.aiSettings,
      now.language,
    ).checkSentence(word, text, _learnerOf(now).summary);
    await _Practice.marked(store, id, _str(check['verdict']));
    // Marked after the language was changed, it is kept for its own.
    await _change(() async {
      if (_snapshot case final snapshot? when identical(store, _store)) {
        final misses = await _Practice.sentenceMisses(store);
        await _commit(snapshot._copyWith(sentenceMisses: misses));
      }
    });
    return check;
  }

  /// Groups of words in the library easily mixed up. The last analysis is
  /// kept, unless [refresh]: words gone since drop out of it, and it says it
  /// is stale. What was answered wrong comes first each time it is shown.
  static Future<Map<String, dynamic>> findConfusables({
    bool refresh = false,
  }) async {
    final now = await load();
    final store = _storeFor(now.language);
    // Words studied go first, so a library past the cap still sends the ones
    // that can be mixed up in use.
    int unstudied(Map<String, dynamic> word) =>
        _statusOf(now.progress['${word['id']}']) == null ? 1 : 0;
    final sent = _sorted(
      now.words,
      (a, b) => unstudied(a).compareTo(unstudied(b)),
    ).take(_maxConfusableWords).toList();
    if (sent.length < 2) {
      throw const AppException('词库里至少要有两个词才能辨析');
    }
    final ai = _Ai(now.aiSettings, now.language);
    final key = _Confusables.keyOf(
      _sorted(sent, (a, b) => (a['id'] as int).compareTo(b['id'] as int)),
      ai.baseUrl,
      ai.model,
    );
    final kept = refresh ? null : await _Confusables.get(store, key);
    final Map<String, dynamic> set;
    if (kept != null) {
      set = _matchedTo(kept, sent, now.language);
    } else {
      set = _matchedTo(
        await ai.findConfusables(sent, _learnerOf(now).summary),
        sent,
        now.language,
      );
      await _Confusables.put(store, key, set);
    }
    return _Practice.ordered(store, set);
  }

  /// A question on words easily mixed up, answered: one answered wrong puts
  /// its group, and the question within it, first the next time.
  static Future<void> answerConfusable({
    required List<int> ids,
    required String prompt,
    required bool right,
  }) async {
    await load();
    await _Practice.answered(_store!, ids, prompt, right);
  }

  /// Says [text] in the language being learned at the rate set; false when
  /// it could not be said.
  static Future<bool> speak(String text) async {
    try {
      return await _Speaker.speak(text, _snapshot?.audioRate ?? 1.0, language);
    } on Exception catch (error) {
      debugPrint('Speaking failed: $error');
      return false;
    }
  }
}
