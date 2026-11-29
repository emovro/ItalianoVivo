import 'package:collection/collection.dart';

const appName = '卷卷的被窝';

/// The width under which the app uses its phone layout.
const maxMobileWidth = 600;

const minTextScale = 0.8;
const maxTextScale = 1.4;

/// A light, soft blue, in place of iOS's own blue: as light as an accent goes
/// and still carries white text, so the theme draws it as it is.
const defaultPrimaryColor = 0xFF4A90E2;

/// The blues that came first before [defaultPrimaryColor]: iOS's, then a deep
/// one that read too dark. Settings that still hold either take the current
/// one on.
const formerPrimaryColors = [0xFF007AFF, 0xFF2F54EB];

// After the blue, the system colors of iOS, in the order of the macOS accent
// colors.
const defaultPrimaryColors = [
  defaultPrimaryColor,
  0xFFCB30E0,
  0xFFFF2D55,
  0xFFFF383C,
  0xFFFF8D28,
  0xFFFFCC00,
  0xFF34C759,
  0xFF8E8E93,
];

const intListEquality = ListEquality<int>();
