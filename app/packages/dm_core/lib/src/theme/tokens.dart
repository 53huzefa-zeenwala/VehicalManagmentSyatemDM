import 'package:flutter/material.dart';

/// Navy Signal colour tokens (D-089, after the client's mockup; replaces Emerald Ops D-017). Navy is the brand and the
/// text/icon colour on light surfaces; yellow ([accent]) is the main action: filled buttons, selected toggles, the
/// scan button. In dark, [primary] is yellow so links and icons stay readable on navy. Read with `context.dm`.
@immutable
class DmColors extends ThemeExtension<DmColors> {
  const DmColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.sunken,
    required this.border,
    required this.text,
    required this.text2,
    required this.text3,
    required this.primary,
    required this.onPrimary,
    required this.pDeep,
    required this.pEnd,
    required this.pSoft,
    required this.onPSoft,
    required this.accent,
    required this.onAccent,
    required this.aSoft,
    required this.aText,
    required this.danger,
    required this.dText,
    required this.dSoft,
    required this.warn,
    required this.wSoft,
    required this.info,
    required this.iSoft,
    required this.neuText,
    required this.neuSoft,
    required this.chrome,
    required this.isDark,
  });

  static const light = DmColors(
    bg: Color(0xFFEEF1F7),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFE9EEF9),
    sunken: Color(0xFFE2E7F2),
    border: Color(0xFFDCE2EE),
    text: Color(0xFF1B2033),
    text2: Color(0xFF4A5168),
    text3: Color(0xFF5F6780),
    primary: Color(0xFF262C45),
    onPrimary: Color(0xFFFFFFFF),
    pDeep: Color(0xFF1C2134),
    pEnd: Color(0xFF353D5E),
    pSoft: Color(0xFFE6EBF8),
    onPSoft: Color(0xFF262C45),
    accent: Color(0xFFFFD60A),
    onAccent: Color(0xFF1B2033),
    aSoft: Color(0xFFFFF4C2),
    aText: Color(0xFF6E5200),
    danger: Color(0xFFD92D20),
    dText: Color(0xFFB42318),
    dSoft: Color(0xFFFDE7E5),
    warn: Color(0xFFB54708),
    wSoft: Color(0xFFFEF0C7),
    info: Color(0xFF175CD3),
    iSoft: Color(0xFFDCEBFF),
    neuText: Color(0xFF4A5168),
    neuSoft: Color(0xFFE6EAF2),
    chrome: Color(0xFFFFFFFF),
    isDark: false,
  );

  static const dark = DmColors(
    bg: Color(0xFF1C2134),
    surface: Color(0xFF262C42),
    surface2: Color(0xFF30374F),
    sunken: Color(0xFF171B2B),
    border: Color(0xFF3A425C),
    text: Color(0xFFF2F4FA),
    text2: Color(0xFFB4BBD0),
    text3: Color(0xFF8E96AE),
    primary: Color(0xFFFFD60A),
    onPrimary: Color(0xFF1B2033),
    pDeep: Color(0xFF151927),
    pEnd: Color(0xFF2B3250),
    pSoft: Color(0xFF3A3A2A),
    onPSoft: Color(0xFFFFE266),
    accent: Color(0xFFFFD60A),
    onAccent: Color(0xFF1B2033),
    aSoft: Color(0xFF3D3615),
    aText: Color(0xFFFFE266),
    danger: Color(0xFFF04438),
    dText: Color(0xFFFF8A80),
    dSoft: Color(0xFF3D1A22),
    warn: Color(0xFFFF9A4D),
    wSoft: Color(0xFF3B2618),
    info: Color(0xFF84ADFF),
    iSoft: Color(0xFF1E2E55),
    neuText: Color(0xFFB4BBD0),
    neuSoft: Color(0xFF30374F),
    chrome: Color(0xFF262C42),
    isDark: true,
  );

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color sunken;
  final Color border;
  final Color text;
  final Color text2;
  final Color text3;
  final Color primary;
  final Color onPrimary;
  final Color pDeep;
  final Color pEnd;
  final Color pSoft;
  final Color onPSoft;

  /// Yellow: the main action (D-089). Never text on light surfaces; use [onAccent] on it.
  final Color accent;
  final Color onAccent;
  final Color aSoft;
  final Color aText;
  final Color danger;
  final Color dText;
  final Color dSoft;
  final Color warn;
  final Color wSoft;
  final Color info;
  final Color iSoft;
  final Color neuText;
  final Color neuSoft;
  final Color chrome;
  final bool isDark;

  /// Hero gradient (135°): pDeep → primary → pEnd in light, pDeep → pEnd in dark.
  LinearGradient get hero => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: isDark ? [pDeep, pEnd] : [pDeep, primary, pEnd],
    stops: isDark ? null : const [0, .62, 1],
  );

  /// Card elevation: a soft shadow in light, a 1 px border in dark.
  List<BoxShadow> get cardShadow => isDark
      ? const []
      : const [
          BoxShadow(color: Color(0x0D0D1B1E), blurRadius: 2, offset: Offset(0, 1)),
          BoxShadow(color: Color(0x2E0D1B1E), blurRadius: 28, spreadRadius: -14, offset: Offset(0, 10)),
        ];

  List<BoxShadow> get primaryGlow => [
    BoxShadow(
      color: isDark ? const Color(0x59FFD60A) : const Color(0x73262C45),
      blurRadius: 24,
      spreadRadius: isDark ? -12 : -10,
      offset: const Offset(0, 10),
    ),
  ];

  @override
  DmColors copyWith() => this;

  @override
  DmColors lerp(ThemeExtension<DmColors>? other, double t) => t < .5 ? this : (other as DmColors? ?? this);
}

/// Spacing and radius tokens (4-pt grid).
abstract final class DmSize {
  static const double gutter = 20;

  /// Space between the header line and the first thing on a page.
  static const double pageTop = 16;
  static const double gap = 14;
  static const double cardPadding = 16;
  static const double rCard = 22;
  static const double rHero = 26;
  static const double rSheet = 30;
  static const double rButton = 17;
  static const double rInput = 16;
  static const double rChip = 12;
  static const double rBadge = 8;
  static const double rTile = 14;
  static const double buttonHeight = 54;
  static const double inputHeight = 52;
  static const double appBarHeight = 64;
}

extension DmThemeX on BuildContext {
  DmColors get dm => Theme.of(this).extension<DmColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}
