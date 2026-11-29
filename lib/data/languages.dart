part of 'italiano.dart';

/// The family a language belongs to: an answer typed in a Romance one is
/// not marked down for its accents (see [Language.plain]).
enum LanguageFamily { westGermanic, romance }

/// A language the app teaches: what it is called, the voice that reads it,
/// the articles a word may start with, and what the AI is told about it, in
/// the words of the prompts in prompts.dart. Italian came first, so its data
/// keeps the place it had before there were others (see [_Store]).
final class Language {
  const Language._({
    required this.code,
    required this.name,
    required this.native,
    required this.family,
    required this.voice,
    required this.articles,
    required this.headword,
    required this.pos,
    required this.preposition,
    required this.collocation,
    required this.fixed,
    required this.patterns,
    required this.idioms,
    required this.placeholders,
    required this.mistakes,
    required this.checks,
    required this.minor,
    required this.grammar,
    required this.confusable,
  });

  /// ISO 639-1: what Google's reader takes, and the folder the data is kept
  /// in.
  final String code;

  /// 中文名，例如 意大利语。
  final String name;

  /// What the language calls itself.
  final String native;
  final LanguageFamily family;

  /// The BCP 47 tag the phone's own voice is asked for.
  final String voice;

  /// What a word may start with that is not the word: each ends in a space,
  /// or in an apostrophe that runs into the word.
  final List<String> articles;

  // What the prompts say of this language, in their words.
  final String headword;
  final String pos;
  final String preposition;
  final String collocation;
  final String fixed;
  final String patterns;
  final String idioms;
  final String placeholders;
  final String mistakes;
  final String checks;
  final String minor;
  final String grammar;
  final String confusable;

  /// The language of [code]; Italian for a code it does not know.
  static Language of(String? code) => all.firstWhere(
    (language) => language.code == code,
    orElse: () => italian,
  );

  /// [text] without the article it starts with, if it has one.
  String withoutArticle(String text) => text
      .trim()
      .replaceAll(_quotes, "'")
      .replaceFirst(_articlePattern, '')
      .trim();

  RegExp get _articlePattern => _articlePatterns[code] ??= RegExp(
    '^(?:${[for (final article in articles) article.endsWith(' ') ? '${RegExp.escape(article.trim())}\\s+' : RegExp.escape(article)].join('|')})',
    caseSensitive: false,
  );

  /// A written answer as it is compared: in lower case, one space between
  /// words and one kind of apostrophe. In the Romance languages, whose
  /// learners often type without them, accents are not held against it; in
  /// German ä and a are letters apart.
  String plain(String text) {
    final plain = text
        .trim()
        .toLowerCase()
        .replaceAll(_quotes, "'")
        .replaceAll(_spaces, ' ');
    if (family != LanguageFamily.romance) {
      return plain;
    }
    return [
      for (final char in plain.split('')) _accentFolds[char] ?? char,
    ].join();
  }

  static const english = Language._(
    code: 'en',
    name: '英语',
    native: 'English',
    family: LanguageFamily.westGermanic,
    voice: 'en-US',
    articles: ['the ', 'to '],
    headword: '单词或短语；动词用原形，名词用单数、不加冠词',
    pos: 'n.、v.、adj.、adv.、prep.、phr.',
    preposition: '常跟的介词，例如 on、in、of、to',
    collocation: 'depend on sth',
    fixed: 'depend on sth、make a decision、look forward to doing sth',
    patterns: 'look for sth / look after sb',
    idioms: 'feel like doing sth、be used to doing sth',
    placeholders: 'sth（某物）、sb（某人）、do / doing（动词原形或 -ing 形式）',
    mistakes: '介词、冠词、时态、单复数、用词搭配',
    checks: '拼写、时态和动词形式、主谓一致、单复数、冠词、介词、用词搭配和语序',
    minor: '标点、大小写、不够地道',
    grammar: '名词提醒可数或不可数、单复数，动词提醒时态、不规则变化和常跟的介词。',
    confusable: 'affect / effect',
  );

  static const german = Language._(
    code: 'de',
    name: '德语',
    native: 'Deutsch',
    family: LanguageFamily.westGermanic,
    voice: 'de-DE',
    articles: [
      'der ',
      'die ',
      'das ',
      'den ',
      'dem ',
      'des ',
      'ein ',
      'eine ',
      'einen ',
      'einem ',
      'einer ',
      'eines ',
    ],
    headword: '单词或短语；动词用不定式，名词带定冠词（der、die、das）且首字母大写',
    pos: 'n.(m)、n.(f)、n.(n)、v.、adj.、adv.、phr.',
    preposition: '支配的介词和格，例如 mit + Dat.、an + Akk.',
    collocation: 'Angst haben vor + Dat.',
    fixed: 'denken an + Akk.、Angst haben vor + Dat.、eine Frage stellen',
    patterns: 'sich freuen auf + Akk. / sich freuen über + Akk.',
    idioms: 'Lust haben, etw. zu tun、es geht um + Akk.',
    placeholders: 'etw.（某物）、jdn. / jdm.（某人，宾格 / 与格）、+ Akk. / + Dat.（支配的格）',
    mistakes: '介词、冠词和格、变位、语序、用词搭配',
    checks: '拼写（包括 ä、ö、ü、ß 和名词首字母大写）、动词变位、名词的性和格、冠词、介词、用词搭配和语序（动词的位置）',
    minor: '标点、大小写、不够地道',
    grammar: '名词提醒冠词（性）和复数，动词提醒变位、可分动词和支配的格与介词。',
    confusable: 'kennen / wissen',
  );

  static const dutch = Language._(
    code: 'nl',
    name: '荷兰语',
    native: 'Nederlands',
    family: LanguageFamily.westGermanic,
    voice: 'nl-NL',
    articles: ['de ', 'het ', 'een ', "'t "],
    headword: '单词或短语；动词用不定式，名词带定冠词（de 或 het）',
    pos: 'n.(de)、n.(het)、v.、adj.、adv.、phr.',
    preposition: '常跟的介词，例如 op、aan、van、met',
    collocation: 'wachten op iemand',
    fixed: 'wachten op iemand、houden van iets、een vraag stellen',
    patterns: 'denken aan iets / denken over iets',
    idioms: 'zin hebben in iets、het eens zijn met iemand',
    placeholders: 'iets（某物）、iemand（某人）、te + inf.（动词不定式）',
    mistakes: '介词、de/het、变位、语序、用词搭配',
    checks: '拼写、动词变位、de/het、单复数、介词、用词搭配和语序（动词的位置）',
    minor: '标点、大小写、不够地道',
    grammar: '名词提醒 de 或 het 和复数，动词提醒变位、可分动词和常跟的介词。',
    confusable: 'kennen / weten',
  );

  static const italian = Language._(
    code: 'it',
    name: '意大利语',
    native: 'Italiano',
    family: LanguageFamily.romance,
    voice: 'it-IT',
    articles: [
      'il ',
      'lo ',
      'la ',
      'i ',
      'gli ',
      'le ',
      'un ',
      'uno ',
      'una ',
      "l'",
      "un'",
    ],
    headword: '单词或短语；动词用不定式，名词保留冠词',
    pos: 'sost.(f)、sost.(m)、v.、agg.、avv.、espr.',
    preposition: '支配介词，例如 di、a、in',
    collocation: 'avere bisogno di qc',
    fixed: 'pensare a qc、avere bisogno di qc、fare una domanda',
    patterns: 'pensare a qc / pensare di + inf.',
    idioms: 'Mi piace + inf.、avere voglia di + inf.',
    placeholders: 'qc（某物）、qn（某人）、inf.（动词不定式）',
    mistakes: '介词、冠词阴阳性、变位、用词搭配',
    checks: '拼写（包括重音符号）、动词变位、名词阴阳性和单复数、冠词、介词、用词搭配和语序',
    minor: '重音、标点、不够地道',
    grammar: '名词提醒冠词/性数，动词提醒变位/介词。',
    confusable: 'sapere / conoscere',
  );

  static const spanish = Language._(
    code: 'es',
    name: '西班牙语',
    native: 'Español',
    family: LanguageFamily.romance,
    voice: 'es-ES',
    articles: ['el ', 'la ', 'los ', 'las ', 'un ', 'una ', 'unos ', 'unas '],
    headword: '单词或短语；动词用不定式，名词保留冠词',
    pos: 'sust.(f)、sust.(m)、v.、adj.、adv.、expr.',
    preposition: '支配介词，例如 de、a、en、con',
    collocation: 'depender de algo',
    fixed: 'pensar en algo、depender de algo、hacer una pregunta',
    patterns: 'pensar en algo / pensar + inf.',
    idioms: 'Me gusta + inf.、tener ganas de + inf.',
    placeholders: 'algo（某物）、alguien（某人）、inf.（动词不定式）',
    mistakes: '介词、冠词阴阳性、ser 和 estar、变位、用词搭配',
    checks: '拼写（包括重音符号和 ñ）、动词变位、名词阴阳性和单复数、冠词、介词、用词搭配和语序',
    minor: '重音、标点、不够地道',
    grammar: '名词提醒冠词/性数，动词提醒变位/介词。',
    confusable: 'ser / estar',
  );

  static const french = Language._(
    code: 'fr',
    name: '法语',
    native: 'Français',
    family: LanguageFamily.romance,
    voice: 'fr-FR',
    articles: ['le ', 'la ', 'les ', 'un ', 'une ', 'des ', "l'"],
    headword: '单词或短语；动词用不定式，名词保留冠词',
    pos: 'n.f.、n.m.、v.、adj.、adv.、loc.',
    preposition: '支配介词，例如 de、à、en',
    collocation: 'avoir besoin de qch',
    fixed: 'penser à qch、avoir besoin de qch、poser une question',
    patterns: 'penser à qch / penser de qch',
    idioms: "J'aime + inf.、avoir envie de + inf.",
    placeholders: 'qch（某物）、qn（某人）、inf.（动词不定式）',
    mistakes: '介词、冠词阴阳性、变位、用词搭配',
    checks: '拼写（包括重音符号和 ç）、动词变位、名词阴阳性和单复数、冠词、介词、用词搭配和语序',
    minor: '重音、标点、不够地道',
    grammar: '名词提醒冠词/性数，动词提醒变位/介词。',
    confusable: 'savoir / connaître',
  );

  static const portuguese = Language._(
    code: 'pt',
    name: '葡萄牙语',
    native: 'Português',
    family: LanguageFamily.romance,
    voice: 'pt-BR',
    articles: ['o ', 'a ', 'os ', 'as ', 'um ', 'uma ', 'uns ', 'umas '],
    headword: '单词或短语；动词用不定式，名词保留冠词',
    pos: 's.f.、s.m.、v.、adj.、adv.、expr.',
    preposition: '支配介词，例如 de、a、em、com',
    collocation: 'precisar de algo',
    fixed: 'pensar em algo、precisar de algo、fazer uma pergunta',
    patterns: 'pensar em algo / pensar + inf.',
    idioms: 'gostar de + inf.、ter vontade de + inf.',
    placeholders: 'algo（某物）、alguém（某人）、inf.（动词不定式）',
    mistakes: '介词、冠词阴阳性、ser 和 estar、变位、用词搭配',
    checks: '拼写（包括重音符号、ã、õ 和 ç）、动词变位、名词阴阳性和单复数、冠词、介词（包括和冠词的缩合）、用词搭配和语序',
    minor: '重音、标点、不够地道',
    grammar: '名词提醒冠词/性数，动词提醒变位/介词。',
    confusable: 'ser / estar',
  );

  static const romanian = Language._(
    code: 'ro',
    name: '罗马尼亚语',
    native: 'Română',
    family: LanguageFamily.romance,
    voice: 'ro-RO',
    articles: ['un ', 'o ', 'a '],
    headword: '单词或短语；动词用带 a 的不定式（例如 a merge），名词用不带冠词的单数形式',
    pos: 's.f.、s.m.、s.n.、vb.、adj.、adv.、expr.',
    preposition: '支配介词，例如 de、la、în、cu',
    collocation: 'a avea nevoie de ceva',
    fixed: 'a se gândi la ceva、a avea nevoie de ceva、a pune o întrebare',
    patterns: 'a se gândi la ceva / a se gândi să + conj.',
    idioms: 'Îmi place să + conj.、a avea chef de ceva',
    placeholders: 'ceva（某物）、cineva（某人）、să + conj.（虚拟式）',
    mistakes: '介词、名词性别和后置冠词、变位、用词搭配',
    checks: '拼写（包括 ă、â、î、ș、ț）、动词变位、名词性别、单复数和后置冠词、介词、用词搭配和语序',
    minor: '变音符号、标点、不够地道',
    grammar: '名词提醒性别、后置冠词和复数，动词提醒变位和介词。',
    confusable: 'a ști / a cunoaște',
  );

  static const catalan = Language._(
    code: 'ca',
    name: '加泰罗尼亚语',
    native: 'Català',
    family: LanguageFamily.romance,
    voice: 'ca-ES',
    articles: [
      'el ',
      'la ',
      'els ',
      'les ',
      'un ',
      'una ',
      'uns ',
      'unes ',
      "l'",
    ],
    headword: '单词或短语；动词用不定式，名词保留冠词',
    pos: 'n.f.、n.m.、v.、adj.、adv.、loc.',
    preposition: '支配介词，例如 de、a、en、amb',
    collocation: 'dependre de alguna cosa',
    fixed: 'pensar en alguna cosa、dependre de alguna cosa、fer una pregunta',
    patterns: 'pensar en alguna cosa / pensar + inf.',
    idioms: "M'agrada + inf.、tenir ganes de + inf.",
    placeholders: 'alguna cosa（某物）、algú（某人）、inf.（动词不定式）',
    mistakes: '介词、冠词阴阳性、ser 和 estar、变位、用词搭配',
    checks: '拼写（包括重音符号、ç 和 l·l）、动词变位、名词阴阳性和单复数、冠词、介词、用词搭配和语序',
    minor: '重音、标点、不够地道',
    grammar: '名词提醒冠词/性数，动词提醒变位/介词。',
    confusable: 'ser / estar',
  );

  /// Every language, in the order they are offered.
  static const all = [
    english,
    german,
    dutch,
    italian,
    spanish,
    french,
    portuguese,
    romanian,
    catalan,
  ];
}

final _articlePatterns = <String, RegExp>{};

/// The accented letters of the Romance languages, as a written answer may
/// leave them: Catalan's middle dot goes as l·l is typed ll.
const _accentFolds = {
  'à': 'a',
  'á': 'a',
  'â': 'a',
  'ä': 'a',
  'ã': 'a',
  'ă': 'a',
  'ç': 'c',
  'è': 'e',
  'é': 'e',
  'ê': 'e',
  'ë': 'e',
  'ì': 'i',
  'í': 'i',
  'î': 'i',
  'ï': 'i',
  'ñ': 'n',
  'ò': 'o',
  'ó': 'o',
  'ô': 'o',
  'ö': 'o',
  'õ': 'o',
  'ș': 's',
  'ş': 's',
  'ț': 't',
  'ţ': 't',
  'ù': 'u',
  'ú': 'u',
  'û': 'u',
  'ü': 'u',
  '·': '',
};
