part of 'italiano.dart';

// The library and the progress through it, as plain JSON maps: the shape they
// are saved in, read back in and shown from. Every reader here is lenient, so
// a field missing or of the wrong type in a file or a backup never throws.

/// Ids of the words imported into the library start here.
const _customIdBase = 1000000;

String _dateKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

String _today() => _dateKey(DateTime.now());

String _yesterday() {
  final now = DateTime.now();
  return _dateKey(DateTime(now.year, now.month, now.day - 1));
}

String _str(Object? value) => switch (value) {
  String() => value,
  num() || bool() => '$value',
  _ => '',
};

int _int(Object? value) => switch (value) {
  num() when value.isFinite => value.toInt(),
  String() => int.tryParse(value) ?? 0,
  _ => 0,
};

Map<String, dynamic> _map(Object? raw) => raw is Map
    ? {for (final entry in raw.entries) '${entry.key}': entry.value}
    : <String, dynamic>{};

List<Map<String, dynamic>> _maps(Object? raw) => raw is List
    ? [
        for (final item in raw)
          if (item is Map) _map(item),
      ]
    : <Map<String, dynamic>>[];

/// The non-blank strings in [raw], trimmed.
List<String> _strings(Object? raw) => raw is List
    ? [
        for (final item in raw)
          if (_str(item).trim() case final text when text.isNotEmpty) text,
      ]
    : <String>[];

Object? _decode(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) {
    return null;
  }
  try {
    return jsonDecode(raw);
  } on FormatException {
    return null;
  }
}

// Words.

/// A word with every field there and of its type.
Map<String, dynamic> _cleanWord(Map<String, dynamic> raw) => {
  'id': _int(raw['id']),
  'italian': _str(raw['italian']).trim(),
  'chinese': _str(raw['chinese']).trim(),
  'pos': _str(raw['pos']).trim(),
  'category': _str(raw['category']),
  'difficulty': _str(raw['difficulty']).trim(),
  'preposition': _str(raw['preposition']).trim(),
  'collocations': _examples(raw['collocations']),
  'examples': _examples(raw['examples']),
  'irregular': _str(raw['irregular']).trim(),
  'note': _str(raw['note']).trim(),
  'userNote': _str(raw['userNote']),
  'batchId': _str(raw['batchId']),
  'importedAt': _int(raw['importedAt']),
  'quiz': _quiz(raw['quiz']),
};

List<Map<String, dynamic>> _examples(Object? raw) => [
  for (final item in _maps(raw))
    if (_str(item['italian'] ?? item['text']).trim() case final text
        when text.isNotEmpty)
      {'italian': text, 'chinese': _str(item['chinese']).trim()},
];

/// The imported words in [raw]: each once, none without its Italian.
List<Map<String, dynamic>> _libraryOf(Object? raw) {
  final seen = <int>{};
  return [
    for (final word in _maps(raw).map(_cleanWord))
      if (word['id'] as int >= _customIdBase &&
          (word['italian'] as String).trim().isNotEmpty &&
          seen.add(word['id'] as int))
        word,
  ];
}

/// A word the AI read off a note, as it goes into the library.
Map<String, dynamic> _wordFromNote(
  Map<String, dynamic> note, {
  required int id,
  required String batchId,
  required int importedAt,
}) => _cleanWord({
  ...note,
  'id': id,
  'category': _str(note['category']).trim().isEmpty ? '单词导入' : note['category'],
  'userNote': '',
  'batchId': batchId,
  'importedAt': importedAt,
});

const _quizKinds = {'cloze', 'spot'};

/// The questions in [raw] that can be asked: a kind known, two options at
/// least, the answer among them. Three at most, each with the answer first
/// among at most four options; the rest are dropped without a word.
List<Map<String, dynamic>> _quiz(Object? raw) =>
    [for (final item in _maps(raw)) ?_question(item)].take(3).toList();

Map<String, dynamic>? _question(Map<String, dynamic> item) {
  final kind = _str(item['kind']);
  final prompt = _str(item['prompt']).trim();
  final answer = _str(item['answer']).trim();
  final options = {..._strings(item['options'])};
  if (!_quizKinds.contains(kind) ||
      prompt.isEmpty ||
      options.length < 2 ||
      !options.contains(answer) ||
      (kind == 'cloze' && !prompt.contains('__'))) {
    return null;
  }
  return {
    'kind': kind,
    'prompt': prompt,
    'promptChinese': _str(item['promptChinese']),
    'options': [
      answer,
      ...options.where((option) => option != answer),
    ].take(4).toList(),
    'answer': answer,
    'note': _str(item['note']).trim(),
  };
}

const _accented = 'àáâãäåèéêëìíîïòóôõöùúûüýÿçñ';
const _plain = 'aaaaaaeeeeiiiiooooouuuuyycn';
final _quotes = RegExp('[’‘`]');
final _spaces = RegExp(r'\s+');
final _marks = RegExp('[̀-ͯ]');

/// The key two spellings of one word share: case, spacing and a leading
/// article set aside, so "La casa" and "casa" are the same word. Italian's
/// keys set accents aside too, as they always have, but in words of one or
/// two letters (e and è differ); in the other languages an accent can tell
/// two words apart (año and ano, schön and schon).
String _lookupKey(String raw, Language language) {
  var key = raw
      .trim()
      .toLowerCase()
      .replaceAll(_quotes, "'")
      .replaceAll(_spaces, ' ')
      .trim();
  for (final article in language.articles) {
    if (key.startsWith(article)) {
      key = key.substring(article.length).trim();
      break;
    }
  }
  if (language != Language.italian) {
    return key;
  }
  final plain = StringBuffer();
  for (final char in key.split('')) {
    final at = _accented.indexOf(char);
    plain.write(at < 0 ? char : _plain[at]);
  }
  final unaccented = plain.toString().replaceAll(_marks, '').trim();
  return unaccented.length <= 2 ? key : unaccented;
}

// Progress.

Map<String, dynamic> _progressOf(Object? raw) {
  final entry = _map(raw);
  final ease = entry['ease'];
  return {
    'status': _statusOf(entry) ?? 'new',
    'interval': _int(entry['interval']).clamp(0, 365),
    'ease': ease is num && ease.isFinite
        ? ease.toDouble().clamp(1.3, 3.0)
        : 2.5,
    'reps': max(0, _int(entry['reps'])),
    'wrongCount': max(0, _int(entry['wrongCount'])),
    'correctStreak': max(0, _int(entry['correctStreak'])),
  };
}

Map<String, dynamic> _entryOf(Object? raw) {
  final entry = _map(raw);
  final ids = entry['wordIds'];
  return {
    'newWords': max(0, _int(entry['newWords'])),
    'reviewed': max(0, _int(entry['reviewed'])),
    'wordIds': {
      if (ids is List)
        for (final rawId in ids)
          if (_int(rawId) case final id when id > 0) id,
    }.toList(),
  };
}

double _round2(double value) => (value * 100).roundToDouble() / 100;

/// [old] after one answer: known puts the next review further off each time,
/// unknown brings the word back tomorrow and makes it come round sooner.
Map<String, dynamic> _rated(Map<String, dynamic> old, {required bool known}) {
  final interval = old['interval'] as int;
  final ease = old['ease'] as double;
  final reps = old['reps'] as int;
  if (known) {
    return {
      ...old,
      'status': 'known',
      'interval': interval <= 0
          ? 1
          : reps <= 1
          ? 3
          : (interval * ease).round().clamp(1, 365),
      'ease': _round2(min(ease + 0.05, 3.0)),
      'reps': reps + 1,
      'correctStreak': (old['correctStreak'] as int) + 1,
    };
  }
  return {
    ...old,
    'status': 'learning',
    'interval': 1,
    'ease': _round2(max(ease - 0.2, 1.3)),
    'reps': 0,
    'wrongCount': (old['wrongCount'] as int) + 1,
    'correctStreak': 0,
  };
}

/// The streak once a word is studied today.
int _streakAfterStudy(int streak, String? lastStudyDate) {
  if (lastStudyDate == _today()) {
    return streak == 0 ? 1 : streak;
  }
  return lastStudyDate == _yesterday() ? streak + 1 : 1;
}

/// The study part of a snapshot, as it is saved and backed up.
Map<String, Object?> _studyJson(AppSnapshot snapshot) => {
  'progress': snapshot.progress,
  'dailyHistory': snapshot.history,
  'settings': snapshot.settings,
  'streak': snapshot.streak,
  'lastStudyDate': snapshot.lastStudyDate,
};

/// A snapshot from the study data saved in [study], made sane: a streak not
/// kept up since yesterday is gone, settings are clamped to what can be set.
AppSnapshot _snapshotOf({
  required Language language,
  required Map<String, dynamic> study,
  required List<Map<String, dynamic>> words,
  required Map<String, dynamic> aiSettings,
  required Map<int, int> sentenceMisses,
}) {
  final settings = _map(study['settings']);
  final goal = settings['dailyGoal'];
  final rate = settings['audioRate'];
  final last = study['lastStudyDate'];
  final lastStudyDate = last is String && last.isNotEmpty ? last : null;
  final kept = lastStudyDate == _today() || lastStudyDate == _yesterday();
  return AppSnapshot(
    language: language,
    words: words,
    progress: {
      for (final MapEntry(:key, :value) in _map(study['progress']).entries)
        if (int.tryParse(key) != null) key: _progressOf(value),
    },
    history: {
      for (final MapEntry(:key, :value) in _map(study['dailyHistory']).entries)
        key: _entryOf(value),
    },
    settings: {
      if (_int(settings['nextWordId']) case final id when id >= _customIdBase)
        'nextWordId': id,
      'dailyGoal': goal is num && goal.isFinite
          ? goal.toInt().clamp(1, 200)
          : 20,
      'audioRate': rate is num && rate.isFinite
          ? rate.toDouble().clamp(0.5, 1.5)
          : 1.0,
    },
    aiSettings: aiSettings,
    streak: kept ? _int(study['streak']) : 0,
    lastStudyDate: lastStudyDate,
    sentenceMisses: sentenceMisses,
  );
}

/// The new words to learn now: what is left of the day's goal, or, with
/// [extra], that many more once it is met. Newest imports first.
List<int> _newWordIds(AppSnapshot snapshot, int extra) {
  final remaining = extra > 0
      ? extra
      : max(0, snapshot.dailyGoal - snapshot.newToday);
  return snapshot.words
      .map((word) => word['id'] as int)
      .where((id) => _statusOf(snapshot.progress['$id']) == null)
      .take(remaining)
      .toList();
}

// Backups: one language's study data at the top level, so an older app
// still reads the progress, with the words and the language beside it. The
// nested {"studyData": ...} form an earlier version wrote still reads, and a
// backup that names no language is Italian, the only one there was.

String _backupOf(AppSnapshot snapshot) => jsonEncode({
  ..._studyJson(snapshot),
  'backupVersion': 2,
  'language': snapshot.language.code,
  'customWords': snapshot.words,
});

/// The study data, the language and, when the backup holds them, the words in
/// [raw]; null when it is not a backup. A word list there but unreadable
/// makes the whole backup invalid rather than empty the library.
({
  Map<String, dynamic> study,
  List<Map<String, dynamic>>? words,
  String language,
})?
_backupFrom(String raw) {
  final root = _decode(raw.startsWith('\uFEFF') ? raw.substring(1) : raw);
  if (root is! Map) {
    return null;
  }
  final map = _map(root);
  final study = map.containsKey('studyData') ? map['studyData'] : map;
  if (study is! Map ||
      (study['progress'] is! Map && study['dailyHistory'] is! Map) ||
      (study.containsKey('progress') && study['progress'] is! Map) ||
      (study.containsKey('dailyHistory') && study['dailyHistory'] is! Map)) {
    return null;
  }
  final words = map['customWords'];
  if (map.containsKey('customWords') && words is! List) {
    return null;
  }
  final library = words is List ? _libraryOf(words) : null;
  if (words is List && library!.length != words.length) {
    return null;
  }
  final language = _str(map['language']).trim();
  return (
    study: _map(study),
    words: library,
    language: language.isEmpty ? Language.italian.code : language,
  );
}

/// A batch of words as CSV, with a BOM so Excel and WPS read it as UTF-8.
/// Cells starting like a formula are quoted with ' so they stay text.
String _csvOf(List<Map<String, dynamic>> words) {
  String cell(Object? value) {
    final text = _str(value);
    final start = text.trimLeft();
    final safe = start.isNotEmpty && '=+-@'.contains(start[0])
        ? "'$text"
        : text;
    return '"${safe.replaceAll('"', '""')}"';
  }

  final header = [
    'italian',
    'chinese',
    'pos',
    'category',
    'difficulty',
    'example_it',
    'example_zh',
    'note',
    'preposition',
    'irregular',
    'batch',
    'imported_at',
    'id',
    'user_note',
    'examples_json',
    'collocations_json',
  ];
  final rows = [
    for (final word in words)
      [
        word['italian'],
        word['chinese'],
        word['pos'],
        word['category'],
        word['difficulty'],
        _maps(word['examples']).firstOrNull?['italian'],
        _maps(word['examples']).firstOrNull?['chinese'],
        word['note'],
        word['preposition'],
        word['irregular'],
        word['batchId'],
        word['importedAt'],
        word['id'],
        word['userNote'],
        jsonEncode(word['examples'] ?? const []),
        jsonEncode(word['collocations'] ?? const []),
      ],
  ];
  return '﻿${[header, ...rows].map((row) => row.map(cell).join(',')).join('\r\n')}';
}

// What the AI is told about the learner: a summary of the library and the
// progress through it, never the library itself.

const _levels = ['A2', 'B1', 'B2', 'C1', 'C2'];

({String level, String summary}) _learnerOf(AppSnapshot snapshot) {
  var easeCount = 0;
  var easeSum = 0.0;
  final levelCounts = <String, int>{};
  final wrongByCategory = <String, int>{};
  for (final word in snapshot.words) {
    final raw = snapshot.progress['${word['id']}'];
    final progress = raw == null ? null : _progressOf(raw);
    if (progress?['status'] == 'known') {
      final level = _str(word['difficulty']).trim().toUpperCase();
      if (level.isNotEmpty) {
        levelCounts[level] = (levelCounts[level] ?? 0) + 1;
      }
    }
    if (progress != null) {
      easeSum += progress['ease'] as double;
      easeCount++;
      final category = _str(word['category']);
      final wrong = progress['wrongCount'] as int;
      if (wrong > 0 && category.trim().isNotEmpty) {
        wrongByCategory[category] = (wrongByCategory[category] ?? 0) + wrong;
      }
    }
  }
  final level = _levels.lastWhere(
    (level) => (levelCounts[level] ?? 0) >= 5,
    orElse: () => 'A2',
  );
  final weak = _byScore(
    wrongByCategory.entries,
    (entry) => entry.value,
  ).take(3).map((entry) => entry.key);
  final summary = StringBuffer()
    ..writeln('学生水平估计：$level')
    ..writeln(
      '已掌握 ${snapshot.knownCount} / 学习中 ${snapshot.learningCount} '
      '/ 新词 ${snapshot.freshCount}',
    );
  if (levelCounts.isNotEmpty) {
    summary.writeln(
      '已掌握词难度分布：'
      '${levelCounts.entries.map((e) => '${e.key} ${e.value}').join('、')}',
    );
  }
  if (weak.isNotEmpty) {
    summary.writeln('易错分类：${weak.join('、')}');
  }
  if (easeCount > 0) {
    summary.writeln('平均 ease：${(easeSum / easeCount).toStringAsFixed(2)}');
  }
  summary.write('连续学习：${snapshot.streak} 天');
  return (level: level, summary: summary.toString());
}

/// Up to ten words the learner has studied that sit near [target]: the same
/// category, part of speech or level, or a spelling that starts alike.
List<Map<String, dynamic>> _relatedWords(
  Map<String, dynamic> target,
  AppSnapshot snapshot,
) {
  final targetKey = _lookupKey(_str(target['italian']), snapshot.language);
  String field(Map<String, dynamic> word, String key) => _str(word[key]);
  final scored = <(int, Map<String, dynamic>)>[];
  for (final word in snapshot.words) {
    if (word['id'] == target['id'] ||
        _statusOf(snapshot.progress['${word['id']}']) == null) {
      continue;
    }
    var score = 0;
    for (final (key, points) in [
      ('category', 3),
      ('pos', 2),
      ('difficulty', 1),
    ]) {
      if (field(target, key).trim().isNotEmpty &&
          field(word, key) == field(target, key)) {
        score += points;
      }
    }
    if (targetKey.length >= 3) {
      final key = _lookupKey(field(word, 'italian'), snapshot.language);
      if (key.length >= 3 && _prefix(key, 4) == _prefix(targetKey, 4)) {
        score += 2;
      }
    }
    scored.add((score, word));
  }
  return [
    for (final (_, word) in _byScore(scored, (item) => item.$1).take(10)) word,
  ];
}

/// [items] by [score], highest first; equal scores keep their order.
List<T> _byScore<T>(Iterable<T> items, num Function(T) score) =>
    _sorted(items, (a, b) => score(b).compareTo(score(a)));

/// [items] sorted by [compare]; the ones it finds equal keep their order.
List<T> _sorted<T>(Iterable<T> items, int Function(T a, T b) compare) {
  final sorted = items.toList();
  mergeSort(sorted, compare: compare);
  return sorted;
}

String _prefix(String text, int length) =>
    text.length <= length ? text : text.substring(0, length);
