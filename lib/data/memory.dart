part of 'italiano.dart';

// What the app remembers of the AI's answers and of the practice: the same
// question is not paid for twice, and what was answered wrong comes first.

/// [url] without the spaces round it or the slashes at its end.
String _bareUrl(String url) => url.trim().replaceFirst(RegExp(r'/+$'), '');

/// The SHA-256 of [parts], each ended by a zero byte, in hex.
String _hashOf(List<String> parts) => sha256.convert([
  for (final part in parts) ...[...utf8.encode(part), 0],
]).toString();

int _now() => DateTime.now().millisecondsSinceEpoch;

/// The AI's explanation of a word, kept in its language's store per word,
/// learner level, service and model; progress is left out of the key, or
/// every answer would miss it. The 200 looked at last stay.
abstract final class _Explanations {
  // v4: the fixed phrases were added, so older ones are asked for again.
  // v5: set against a word truly mixed up with it, or none.
  static const _prefix = 'v5|';
  static const _max = 200;

  static String keyOf(
    Map<String, dynamic> word,
    String level,
    String baseUrl,
    String model,
  ) =>
      _prefix +
      _hashOf([
        _bareUrl(baseUrl),
        model,
        _str(word['italian']),
        _str(word['chinese']),
        _str(word['pos']),
        level,
      ]);

  static Future<Map<String, dynamic>> _all(_Store store) async {
    if (store.explained case final explained?) return explained;
    final saved = await store.explanations.read();
    return store.explained ??= _map(saved);
  }

  static Future<Map<String, dynamic>?> get(_Store store, String key) async {
    final entries = await _all(store);
    final entry = _map(entries[key]);
    if (entry['value'] is! Map) {
      return null;
    }
    entries[key] = {...entry, 'at': _now()};
    unawaited(store.explanations.write(entries).catchError(_reportWrite));
    return _explanation(entry['value']);
  }

  static Future<void> put(
    _Store store,
    String key,
    Map<String, dynamic> value,
  ) async {
    final entries = await _all(store);
    entries[key] = {'value': value, 'at': _now()};
    final oldest = _byScore(
      entries.entries,
      (entry) => _int(_map(entry.value)['at']),
    ).skip(_max).map((entry) => entry.key).toList();
    oldest.forEach(entries.remove);
    await store.explanations.write(entries);
  }
}

/// What the AI read off a note photo or text, kept per service, model and
/// content, so the same note is not paid for twice. The OS may clear it.
abstract final class _NoteCache {
  // Bumped when the note prompt asks for something else, so results read
  // under the old one are not used again.
  static const _version = 'quiz-1';
  static const _max = 20;
  static const _maxBytes = 512 * 1024;

  static Future<Map<String, dynamic>> readOrAnalyze(
    _Ai ai,
    List<int> content,
    Future<Map<String, dynamic>> Function() analyze,
  ) async {
    final key = sha256.convert([
      ...utf8.encode(
        '$_version\n'
        '${ai.language == Language.italian ? '' : '${ai.language.code}\n'}'
        '${_bareUrl(ai.baseUrl)}\n${ai.model}\n',
      ),
      ...content,
    ]).toString();
    if (await _get(key) case final cached?) return cached;
    final result = await analyze();
    await _put(key, result);
    return result;
  }

  static Future<Directory> get _dir async => Directory(
    '${(await _cacheDir()).path}/note_analysis',
  ).create(recursive: true);

  static Future<Map<String, dynamic>?> _get(String key) async {
    try {
      final file = File('${(await _dir).path}/$key.json');
      if (!await file.exists() || await file.length() > _maxBytes) {
        return null;
      }
      await file.setLastModified(DateTime.now());
      return _noteAnalysis(jsonDecode(await file.readAsString()));
    } on Exception {
      return null;
    }
  }

  static Future<void> _put(String key, Map<String, dynamic> analysis) async {
    try {
      final dir = await _dir;
      final temp = File('${dir.path}/$key.tmp');
      await temp.writeAsString(jsonEncode(analysis));
      await temp.rename('${dir.path}/$key.json');
      final files = [
        for (final file in dir.listSync())
          if (file is File && file.path.endsWith('.json')) file,
      ];
      for (final file in _byScore(
        files,
        (file) => file.lastModifiedSync().millisecondsSinceEpoch,
      ).skip(_max)) {
        file.deleteSync();
      }
    } on Exception {
      // A cache that cannot be written is only a cache missed.
    }
  }
}

/// The last analysis of words easily mixed up. It stands, the library changed
/// or not, until a refresh asks for a new one: [get] marks it stale when the
/// library, service or model differ from [keyOf]'s. One made under an older
/// prompt is not given.
abstract final class _Confusables {
  // v2: shorter explanations, each question's meaning apart from it.
  // v3: usage in place of examples.
  // v4: a higher bar, and at most four groups.
  // v5: a word from outside the library may join one from it.
  // v6: words one Chinese word stands for; each group says why it is one.
  static const _version = 'v6';

  static String keyOf(
    List<Map<String, dynamic>> words,
    String baseUrl,
    String model,
  ) => _hashOf([
    _version,
    _bareUrl(baseUrl),
    model,
    for (final word in words) ...[_str(word['italian']), _str(word['chinese'])],
  ]);

  static Future<Map<String, dynamic>?> get(_Store store, String key) async {
    final saved = _map(await store.confusables.read());
    final version = saved['version'];
    if ((version != null && version != _version) || saved['value'] is! Map) {
      return null;
    }
    return {..._map(saved['value']), 'stale': saved['key'] != key};
  }

  static Future<void> put(_Store store, String key, Map<String, dynamic> set) =>
      store.confusables.write({
        'key': key,
        'version': _version,
        'value': {...set, 'stale': false},
      });

  /// The analysis the Android app kept.
  static Future<void> adopt(_Store store, Object? legacy) async {
    final saved = _map(legacy);
    final value = _decode(saved['value']);
    if (value is Map) {
      await store.confusables.write({
        'key': saved['key'],
        'version': saved['version'],
        'value': value,
      });
    }
  }
}

/// [set] with only the groups that hold a word of [words], the library: such
/// a word is spelled and numbered as there (the AI at times drops an
/// article), and one from outside it is kept as the AI wrote it, numbered 0.
/// Only the questions whose answer is an option are kept.
Map<String, dynamic> _matchedTo(
  Map<String, dynamic> set,
  List<Map<String, dynamic>> words,
  Language language,
) {
  String keyOf(Object? text) =>
      language.withoutArticle(_str(text)).toLowerCase();
  final byKey = <String, Map<String, dynamic>>{};
  for (final word in words) {
    byKey.putIfAbsent(keyOf(word['italian']), () => word);
  }
  final groups = <Map<String, dynamic>>[];
  for (final group in _maps(set['groups'])) {
    final seen = <String>{};
    final members = <Map<String, dynamic>>[];
    for (final item in _maps(group['words'])) {
      final written = _str(item['word'] ?? item['italian']).trim();
      final key = keyOf(written);
      if (key.isEmpty || !seen.add(key)) {
        continue;
      }
      final word = byKey[key];
      final chinese = _str(item['chinese']).trim();
      members.add({
        'id': word?['id'] ?? 0,
        'italian': word?['italian'] ?? written,
        'chinese': chinese.isEmpty ? _str(word?['chinese']) : chinese,
        'example': _str(item['example']),
        'exampleChinese': _str(item['exampleChinese']),
      });
    }
    if (members.length < 2 || !members.any((word) => _int(word['id']) > 0)) {
      continue;
    }
    // The AI at times calls any two words alike to look at.
    final why = _str(group['why']).trim();
    if (why == 'spelling' && !_lookAlike(members, language)) {
      continue;
    }
    groups.add({
      'words': members,
      'why': why,
      'tip': _str(group['tip']),
      'quiz': [for (final question in _maps(group['quiz'])) ?_choice(question)],
    });
  }
  final note = _str(set['note']);
  return {
    'groups': groups,
    'note': groups.isEmpty && note.trim().isEmpty
        ? '暂时没有找到容易混淆的词，多导入一些词后再试。'
        : note,
    'stale': set['stale'] == true,
  };
}

/// Whether two of [words] are spelled within two letters of each other, as
/// words mixed up for their look are.
bool _lookAlike(List<Map<String, dynamic>> words, Language language) {
  final spelled = [
    for (final word in words)
      language.withoutArticle(_str(word['italian'])).toLowerCase(),
  ];
  for (var i = 0; i < spelled.length; i++) {
    for (var j = i + 1; j < spelled.length; j++) {
      if (_editDistance(spelled[i], spelled[j]) <= 2) {
        return true;
      }
    }
  }
  return false;
}

/// The fewest letters put in, taken out or changed to turn [a] into [b].
int _editDistance(String a, String b) {
  var previous = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final current = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      current[j] = min(
        min(previous[j], current[j - 1]) + 1,
        previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      );
    }
    previous = current;
  }
  return previous[b.length];
}

Map<String, dynamic>? _choice(Map<String, dynamic> raw) {
  final options = [
    if (raw['options'] case final List list)
      for (final option in list) _str(option),
  ];
  final answer = _str(raw['answer']);
  if (options.length < 2 || !options.contains(answer)) {
    return null;
  }
  return {
    'kind': _str(raw['kind']),
    'prompt': _str(raw['prompt']),
    'promptChinese': _str(raw['promptChinese']),
    'options': options,
    'answer': answer,
    'note': _str(raw['note']),
  };
}

/// What was answered wrong in the practice, so it comes first: groups of words
/// easily mixed up (by their words' ids, so a new analysis still knows them)
/// with the count not yet answered right since, the questions by their text,
/// and the words a sentence was written wrong with. The latest 300 of each.
abstract final class _Practice {
  static const _max = 300;

  static Future<Map<String, dynamic>> _load(_Store store) async {
    if (store.misses case final misses?) {
      return misses;
    }
    final saved = _map(await store.practice.read());
    return store.misses ??= {
      'groups': _map(saved['groups']),
      'prompts': _map(saved['prompts']),
      'words': _map(saved['words']),
    };
  }

  /// A group by the ids of its words in the library; a word from outside it
  /// has none.
  static String _groupKey(Iterable<Object?> ids) => ([
    for (final id in ids)
      if (_int(id) > 0) _int(id),
  ]..sort()).join(',');

  /// The words a sentence was last written wrong with, and when.
  static Future<Map<int, int>> sentenceMisses(_Store store) async => {
    for (final MapEntry(:key, :value) in _map(
      (await _load(store))['words'],
    ).entries)
      ?int.tryParse(key): _int(value),
  };

  /// A question on words easily mixed up, answered: wrong counts one against
  /// its group and marks the question; right takes one off and clears it.
  static Future<void> answered(
    _Store store,
    List<int> ids,
    String prompt,
    bool right,
  ) async {
    final misses = await _load(store);
    final groups = _map(misses['groups']);
    final prompts = _map(misses['prompts']);
    final key = _groupKey(ids);
    final count = _int(_map(groups[key])['count']);
    if (right) {
      prompts.remove(prompt);
      if (count <= 1) {
        groups.remove(key);
      } else {
        groups[key] = {..._map(groups[key]), 'count': count - 1};
      }
    } else {
      if (prompt.trim().isNotEmpty) {
        prompts[prompt] = _now();
      }
      groups[key] = {'count': count + 1, 'at': _now()};
    }
    misses['groups'] = _latest(groups, (mark) => _int(_map(mark)['at']));
    misses['prompts'] = _latest(prompts, _int);
    await store.practice.write(misses);
  }

  /// A sentence with [wordId] marked: wrong is kept, anything better clears it.
  static Future<void> marked(_Store store, int wordId, String verdict) async {
    final misses = await _load(store);
    final words = _map(misses['words']);
    if (verdict == 'wrong') {
      words['$wordId'] = _now();
    } else if (words.remove('$wordId') == null) {
      return;
    }
    misses['words'] = _latest(words, _int);
    await store.practice.write(misses);
  }

  /// [set] with the groups answered wrong first, most misses then latest
  /// first, and within each group the questions answered wrong first; the
  /// rest in the order the AI gave.
  static Future<Map<String, dynamic>> ordered(
    _Store store,
    Map<String, dynamic> set,
  ) async {
    final misses = await _load(store);
    final groups = _map(misses['groups']);
    final prompts = _map(misses['prompts']);
    if (groups.isEmpty && prompts.isEmpty) {
      return set;
    }
    Map<String, dynamic> markOf(Map<String, dynamic> group) => _map(
      groups[_groupKey([for (final word in _maps(group['words'])) word['id']])],
    );
    final sorted = _sorted(_maps(set['groups']), (a, b) {
      final count = _int(
        markOf(b)['count'],
      ).compareTo(_int(markOf(a)['count']));
      return count != 0
          ? count
          : _int(markOf(b)['at']).compareTo(_int(markOf(a)['at']));
    });
    return {
      ...set,
      'groups': [
        for (final group in sorted)
          {
            ...group,
            'quiz': _byScore(
              _maps(group['quiz']),
              (question) => _int(prompts[_str(question['prompt'])]),
            ),
          },
      ],
    };
  }

  static Map<String, dynamic> _latest(
    Map<String, dynamic> marks,
    int Function(Object?) at,
  ) => marks.length <= _max
      ? marks
      : {
          for (final entry in _byScore(
            marks.entries,
            (entry) => at(entry.value),
          ).take(_max))
            entry.key: entry.value,
        };

  /// What the Android app kept.
  static Future<void> adopt(_Store store, Object? legacy) async {
    final saved = _decode(legacy);
    if (saved is Map) {
      store.misses = null;
      await store.practice.write(saved);
    }
  }
}
