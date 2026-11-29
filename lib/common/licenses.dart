import 'package:flutter/foundation.dart';

/// Adds the notices of what the app carries that no package brings with it:
/// the emoji font and the icons traced from Lucide and Tabler. Every package's
/// own licence, the app's included, comes from Flutter's NOTICES.
void addAppLicenses() {
  LicenseRegistry.addLicense(
    () => Stream.fromIterable(const [
      LicenseEntryWithLineBreaks(['Twemoji'], _twemoji),
      LicenseEntryWithLineBreaks(['Lucide'], _lucide),
      LicenseEntryWithLineBreaks(['Lucide'], _feather),
      LicenseEntryWithLineBreaks(['Tabler Icons'], _tabler),
    ]),
  );
}

const _twemoji = '''Twemoji
https://github.com/twitter/twemoji

Copyright 2019 Twitter, Inc and other contributors

Graphics licensed under CC-BY 4.0:
https://creativecommons.org/licenses/by/4.0/

The app's emoji font, Twemoji.Mozilla.ttf, is Mozilla's build of these
graphics: https://github.com/mozilla/twemoji-colr''';

const _lucide = '''ISC License

Copyright (c) 2026 Lucide Icons and Contributors

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.''';

const _feather = '''The MIT License (MIT) (for the icons derived from Feather)

Copyright (c) 2013-present Cole Bemis

$_mit''';

const _tabler = '''MIT License

Copyright (c) 2020-2025 Paweł Kuna

$_mit''';

const _mit =
    '''Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.''';
