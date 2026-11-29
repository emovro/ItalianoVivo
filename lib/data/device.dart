part of 'italiano.dart';

// What only the phone itself does, and where the app keeps its files. Android
// answers the channel in MainActivity.kt, iOS in AppDelegate.swift.

const _channel = MethodChannel('com.ren.italianovivo/app');

/// The app's own data: Android's files folder, iOS's Application Support.
Future<Directory> _dataDir() => _data ??= getApplicationSupportDirectory().then(
  (dir) => dir.create(recursive: true),
);

/// What the OS may clear when room runs out.
Future<Directory> _cacheDir() => _cache ??= getApplicationCacheDirectory().then(
  (dir) => dir.create(recursive: true),
);

Future<Directory>? _data, _cache;

void _reportWrite(Object error) => debugPrint('Write failed: $error');

/// One JSON value in a file of its own. A write goes to a temporary file that
/// then takes the file's place, so one cut short leaves the last whole one;
/// writes asked for while one runs fold into the newest.
class _JsonFile {
  _JsonFile(this.name);

  final String name;
  Object? _next;
  var _dirty = false;
  Future<void>? _writing;

  Future<File> get _file async => File('${(await _dataDir()).path}/$name');

  /// What was written last; null when nothing was. A file that does not read
  /// as JSON is moved aside, never written over.
  Future<Object?> read() async {
    await _writing;
    final file = await _file;
    if (!await file.exists()) {
      return null;
    }
    try {
      return jsonDecode(await file.readAsString());
    } on FormatException {
      await file.rename('${file.path}.broken-${_now()}');
      return null;
    }
  }

  Future<void> write(Object? value) {
    _next = value;
    _dirty = true;
    return _writing ??= _drain();
  }

  Future<void> _drain() async {
    try {
      final file = await _file;
      await file.parent.create(recursive: true);
      while (_dirty) {
        final text = jsonEncode(_next);
        _dirty = false;
        _next = null;
        final temp = File('${file.path}.tmp');
        try {
          await temp.writeAsString(text, flush: true);
          await temp.rename(file.path);
        } on FileSystemException {
          if (!_dirty) rethrow;
        }
      }
    } finally {
      _writing = null;
    }
  }
}

/// One language's files. Italian's are at the top of the data folder, where
/// they were before there were other languages; another's are in a folder
/// named by its code.
class _Store {
  _Store(this.language);

  final Language language;
  late final study = _file('study.json');
  late final words = _file('words.json');
  late final explanations = _file('explanations.json');
  late final confusables = _file('confusables.json');
  late final practice = _file('practice.json');

  /// What [_Explanations] and [_Practice] hold of their files once read.
  Map<String, dynamic>? explained, misses;

  _JsonFile _file(String name) =>
      _JsonFile(language == Language.italian ? name : '${language.code}/$name');
}

/// The AI settings, kept encrypted by the phone: Android's Keystore, iOS's
/// Keychain. The key never goes into a backup.
Future<Map<String, dynamic>> _readAiSettings() async {
  String? raw;
  try {
    raw = await _channel.invokeMethod<String>('readSettings');
  } on PlatformException catch (error) {
    // Settings that cannot be read are set again, not a reason not to start.
    debugPrint('Reading the AI settings failed: $error');
  }
  return _cleanAiSettings(_map(_decode(raw)));
}

/// AI settings with every field there: the key, the address and model it is
/// for, and the key last used with each model, so switching back finds it.
Map<String, dynamic> _cleanAiSettings(Map<String, dynamic> raw) {
  final model = _str(raw['model']).trim();
  final baseUrl = _str(raw['baseUrl']).trim();
  return {
    'apiKey': _str(raw['apiKey']).trim(),
    'baseUrl': baseUrl.isEmpty ? 'https://api.deepseek.com' : baseUrl,
    // Models taken off the list become the same service's newer one.
    'model':
        _retiredModels[model] ?? (model.isEmpty ? 'deepseek-flash' : model),
    'apiKeysByModel': <String, String>{
      for (final MapEntry(:key, :value) in _map(raw['apiKeysByModel']).entries)
        if (value is String) key: value,
    },
  };
}

const _retiredModels = {'qwen3.8-max': 'qwen4-max', 'glm-4v': 'glm-5.3-flash'};

Future<void> _writeAiSettings(Map<String, dynamic> settings) => _channel
    .invokeMethod<void>('writeSettings', {'value': jsonEncode(settings)});

/// What the Android app kept before its data moved here; nothing on iOS.
Future<Map<String, dynamic>> _legacyData() async {
  try {
    return _map(await _channel.invokeMethod<Object?>('legacyData'));
  } on MissingPluginException {
    return {};
  }
}

/// The photo at [path], upright, at most 1600 px on its long side, as a JPEG
/// small enough to send.
Future<Uint8List> _preparedJpeg(String path) async {
  final jpeg = await _channel.invokeMethod<Uint8List>('prepareJpeg', {
    'path': path,
  });
  if (jpeg == null || jpeg.isEmpty) {
    throw const AppException('无法读取照片');
  }
  return jpeg;
}

/// Words spoken in [Language]: a recording kept from before, else one
/// fetched once from Google Translate's reader and kept (64 MB of them, the
/// ones played last), else the phone's own voice for the language.
abstract final class _Speaker {
  static const _maxBytes = 64 * 1024 * 1024;
  static final _downloads = <String, Future<bool>>{};
  static var _asked = 0;

  /// Whether it was spoken. A word asked for after this one cuts it off.
  static Future<bool> speak(String text, double rate, Language language) async {
    final words = text.trim();
    if (words.isEmpty) {
      return true;
    }
    final ask = ++_asked;
    unawaited(
      _channel.invokeMethod<void>('stopSpeaking').catchError(_reportPlayback),
    );
    try {
      if (await _play(words, rate, language, ask)) {
        return true;
      }
    } on Exception catch (error) {
      _reportPlayback(error);
    }
    if (ask != _asked) {
      return true;
    }
    return await _channel.invokeMethod<bool>('say', {
          'text': words,
          'rate': rate,
          'language': language.voice,
        }) ==
        true;
  }

  static void _reportPlayback(Object error) =>
      debugPrint('Audio cache: $error');

  static Future<bool> _play(
    String words,
    double rate,
    Language language,
    int ask,
  ) async {
    final dir = await _dir;
    // Italian's recordings keep the names they had before other languages.
    final name = sha1
        .convert(
          utf8.encode(
            language == Language.italian ? words : '${language.code}\n$words',
          ),
        )
        .toString();
    final file = File('${dir.path}/$name.mp3');
    final kept = await file.exists() && await file.length() > 0;
    if (ask != _asked) {
      return true;
    }
    if (!kept &&
        !await _downloads.putIfAbsent(name, () async {
          try {
            return await _fetch(words, language, file);
          } finally {
            _downloads.remove(name);
          }
        })) {
      return false;
    }
    if (ask != _asked) {
      return true;
    }
    final played = await _channel.invokeMethod<bool>('play', {
      'path': file.path,
      'rate': rate,
    });
    if (played == true) {
      unawaited(
        file.setLastModified(DateTime.now()).catchError(_reportPlayback),
      );
      return true;
    }
    // A recording that does not play is fetched afresh next time.
    await file.delete();
    return false;
  }

  static Future<Directory> get _dir async {
    final dir = Directory('${(await _cacheDir()).path}/pronunciation');
    if (!await dir.exists()) {
      // Where the Android app kept them, before they counted as a cache.
      final old = Directory('${(await _dataDir()).path}/pronunciation');
      if (await old.exists()) {
        try {
          return await old.rename(dir.path);
        } on FileSystemException {
          // Another request may already have moved the recordings.
        }
      }
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<bool> _fetch(String text, Language language, File file) async {
    final part = File('${file.path}.part');
    try {
      final request = await _http
          .getUrl(
            Uri.https('translate.google.com', '/translate_tts', {
              'ie': 'UTF-8',
              'client': 'tw-ob',
              'tl': language.code,
              'q': text,
            }),
          )
          .timeout(const Duration(seconds: 5));
      request.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
      final response = await request.close().timeout(
        const Duration(seconds: 8),
      );
      if (response.statusCode != 200 ||
          response.headers.contentType?.primaryType != 'audio') {
        await response.drain<void>().timeout(const Duration(seconds: 8));
        return false;
      }
      final sink = part.openWrite();
      try {
        await sink.addStream(response.timeout(const Duration(seconds: 8)));
      } finally {
        await sink.close();
      }
      if (await part.length() == 0) {
        await part.delete();
        return false;
      }
      await part.rename(file.path);
      unawaited(_trim(file.parent).catchError(_reportPlayback));
      return true;
    } on Exception {
      if (await part.exists()) {
        await part.delete().catchError((_) => part);
      }
      return false;
    }
  }

  static Future<void> _trim(Directory dir) async {
    final files = [
      for (final entity in dir.listSync())
        if (entity is File && entity.path.endsWith('.mp3')) entity,
    ];
    var total = files.fold(0, (sum, file) => sum + file.lengthSync());
    if (total <= _maxBytes) {
      return;
    }
    for (final file in _sorted(
      files,
      (a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()),
    )) {
      if (total <= _maxBytes * 3 ~/ 4) {
        break;
      }
      total -= file.lengthSync();
      file.deleteSync();
    }
  }
}

/// Up to nine photos picked from the gallery, or one taken now.
Future<List<String>> _pickPhotos({required bool camera}) async {
  final picker = ImagePicker();
  if (camera) {
    final photo = await picker.pickImage(
      source: ImageSource.camera,
      requestFullMetadata: false,
    );
    return [?photo?.path];
  }
  final photos = await picker.pickMultiImage(
    limit: 9,
    requestFullMetadata: false,
  );
  return [for (final photo in photos.take(9)) photo.path];
}

/// Saves [text] to a file the user names and places; false when they do not.
Future<bool> _saveText(String fileName, String text, String mimeType) async {
  final saved = await FilePicker.saveFile(
    fileName: fileName,
    bytes: Uint8List.fromList(utf8.encode(text)),
    mimeType: mimeType,
  );
  return saved != null;
}

/// The text of a backup file the user picks, at most [_maxBackupBytes]; null
/// when they pick none.
Future<String?> _openBackup() async {
  final file = await FilePicker.pickFile();
  if (file == null) {
    return null;
  }
  if ((file.lengthSync() ?? 0) > _maxBackupBytes) {
    throw const AppException('备份文件超过 5 MB');
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in file.readAsByteStream()) {
    if (bytes.length + chunk.length > _maxBackupBytes) {
      throw const AppException('备份文件超过 5 MB');
    }
    bytes.add(chunk);
  }
  try {
    return utf8.decode(bytes.takeBytes());
  } on FormatException {
    throw const AppException('备份文件不是有效的 UTF-8');
  }
}
