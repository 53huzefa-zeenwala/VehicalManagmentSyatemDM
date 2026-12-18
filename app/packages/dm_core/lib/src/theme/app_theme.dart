
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// Plus Jakarta Sans is a variable font: weights are set through the `wght` axis as well as [FontWeight].
const String dmFontFamily = 'packages/dm_core/PlusJakartaSans';

TextStyle dmStyle(double size, FontWeight weight, {double? spacing, double? height, Color? color, bool tabular = false}) =>
    TextStyle(
      fontFamily: dmFontFamily,
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
      letterSpacing: spacing,
      height: height,
      color: color,
    );

/// Material 3 themes built from the Navy Signal tokens (D-089), light and dark as complete systems: navy top bars with
/// centred bold titles, yellow filled buttons and selected toggles, white (light) or navy (dark) cards.
abstract final class AppTheme {
  static ThemeData light() => _build(DmColors.light);

  /// One shared light theme, for the white cards drawn on navy in dark (AppCard, D-090).
  static final ThemeData lightTheme = light();

  /// The dark theme, for screens that are navy in both themes (sign-in).
  static final ThemeData darkTheme = dark();

  /// Input fields on a navy page (WhiteField, D-090): the light theme, with the label kept inside the white field and
  /// the lines under it (error, help) readable on navy.
  static final ThemeData fieldOnNavy = _fieldOnNavy();

  static ThemeData _fieldOnNavy() {
    const c = DmColors.light;
    const d = DmColors.dark;
    _InsideLabelBorder border(Color color, double width) => _InsideLabelBorder(
      borderRadius: BorderRadius.circular(DmSize.rInput),
      borderSide: BorderSide(color: color, width: width),
    );
    return lightTheme.copyWith(
      inputDecorationTheme: lightTheme.inputDecorationTheme.copyWith(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        border: border(c.border, 1.5),
        enabledBorder: border(c.border, 1.5),
        focusedBorder: border(d.accent, 2.5),
        errorBorder: border(d.danger, 2),
        focusedErrorBorder: border(d.danger, 2.5),
        errorStyle: dmStyle(12.5, FontWeight.w600, color: d.dText),
        helperStyle: dmStyle(12.5, FontWeight.w500, color: d.text2),
        counterStyle: dmStyle(12, FontWeight.w500, color: d.text2),
      ),
    );
  }

  static ThemeData dark() => _build(DmColors.dark);

  static ThemeData _build(DmColors c) {
    // Secondary buttons, toggles and chips are white with navy text in both themes (D-090).
    const w = DmColors.light;
    final scheme = ColorScheme(
      brightness: c.isDark ? Brightness.dark : Brightness.light,
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.pSoft,
      onPrimaryContainer: c.onPSoft,
      secondary: c.accent,
      onSecondary: c.onAccent,
      secondaryContainer: c.pSoft,
      onSecondaryContainer: c.onPSoft,
      tertiary: c.info,
      onTertiary: Colors.white,
      error: c.danger,
      onError: Colors.white,
      errorContainer: c.dSoft,
      onErrorContainer: c.dText,
      surface: c.surface,
      onSurface: c.text,
      onSurfaceVariant: c.text2,
      surfaceContainerLowest: c.bg,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface2,
      surfaceContainerHigh: c.surface2,
      surfaceContainerHighest: c.sunken,
      outline: c.border,
      outlineVariant: c.border,
    );

    final text = TextTheme(
      displaySmall: dmStyle(30, FontWeight.w800, spacing: -.8, color: c.text),
      headlineMedium: dmStyle(28, FontWeight.w800, spacing: -.6, color: c.text),
      headlineSmall: dmStyle(24, FontWeight.w800, color: c.text),
      titleLarge: dmStyle(20, FontWeight.w800, spacing: -.3, color: c.text),
      titleMedium: dmStyle(16.5, FontWeight.w700, color: c.text),
      titleSmall: dmStyle(15, FontWeight.w700, color: c.text),
      bodyLarge: dmStyle(15, FontWeight.w500, color: c.text),
      bodyMedium: dmStyle(14.5, FontWeight.w400, height: 1.45, color: c.text2),
      bodySmall: dmStyle(13, FontWeight.w400, color: c.text2),
      labelLarge: dmStyle(15.5, FontWeight.w700),
      labelMedium: dmStyle(13, FontWeight.w700, color: c.text),
      labelSmall: dmStyle(12, FontWeight.w500, color: c.text3),
    );

    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(DmSize.rButton));
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(DmSize.rInput),
      borderSide: BorderSide(color: c.border, width: 1.5),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      fontFamily: dmFontFamily,
      textTheme: text,
      extensions: [c],
      // Navy bar, big white centred title over a thin line, as in the client's mockup (D-089, D-090). In dark the bar
      // is the page's own navy, so only the line divides them.
      appBarTheme: AppBarTheme(
        backgroundColor: c.isDark ? c.bg : c.pDeep,
        shape: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: .28))),
        toolbarHeight: DmSize.appBarHeight,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: dmStyle(23, FontWeight.w800, spacing: -.3, color: Colors.white),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          disabledBackgroundColor: c.sunken,
          disabledForegroundColor: c.text3,
          minimumSize: const Size.fromHeight(DmSize.buttonHeight),
          shape: buttonShape,
          textStyle: text.labelLarge,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        extendedTextStyle: text.labelLarge,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: w.surface,
          foregroundColor: w.text,
          disabledForegroundColor: w.text3,
          side: BorderSide(color: w.border, width: 1.5),
          minimumSize: const Size.fromHeight(DmSize.buttonHeight),
          shape: buttonShape,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: c.primary, textStyle: dmStyle(14, FontWeight.w700)),
      ),
      // Set here, or a field on a white card in the dark theme keeps the page's yellow cursor.
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.primary,
        selectionColor: c.primary.withValues(alpha: .25),
        selectionHandleColor: c.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.isDark ? c.surface2 : c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(borderSide: BorderSide(color: c.primary, width: 2)),
        errorBorder: inputBorder.copyWith(borderSide: BorderSide(color: c.danger, width: 1.5)),
        focusedErrorBorder: inputBorder.copyWith(borderSide: BorderSide(color: c.danger, width: 2)),
        labelStyle: dmStyle(14, FontWeight.w500, color: c.text2),
        hintStyle: dmStyle(15, FontWeight.w400, color: c.text3),
        errorStyle: dmStyle(12.5, FontWeight.w600, color: c.dText),
        prefixIconColor: c.text3,
        suffixIconColor: c.text3,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: w.surface,
        selectedColor: c.accent,
        labelStyle: dmStyle(13.5, FontWeight.w600, color: w.text),
        secondaryLabelStyle: dmStyle(13.5, FontWeight.w600, color: c.onAccent),
        side: BorderSide(color: w.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DmSize.rChip)),
        showCheckmark: false,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DmSize.rCard),
          side: c.isDark ? BorderSide(color: c.border) : BorderSide.none,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.isDark ? c.surface2 : c.surface,
        showDragHandle: true,
        dragHandleColor: c.border,
        dragHandleSize: const Size(44, 5),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(DmSize.rSheet))),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          textStyle: WidgetStatePropertyAll(dmStyle(14, FontWeight.w700)),
          side: WidgetStatePropertyAll(BorderSide(color: w.border)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.accent : w.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.onAccent : w.text),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.chrome,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.accent,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? c.onAccent : c.text3),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => dmStyle(12, FontWeight.w700, color: s.contains(WidgetState.selected) ? c.text : c.text3),
        ),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.isDark ? c.surface2 : c.text,
        contentTextStyle: dmStyle(14, FontWeight.w600, color: c.isDark ? c.text : c.bg),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary),
      radioTheme: RadioThemeData(fillColor: WidgetStatePropertyAll(c.primary)),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.primary : null),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
    );
  }
}

/// A rounded outline whose floating label stays inside the field instead of cutting the top edge, where it would be
/// half on white and half on navy.
class _InsideLabelBorder extends OutlineInputBorder {
  const _InsideLabelBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  _InsideLabelBorder copyWith({BorderSide? borderSide, BorderRadius? borderRadius, double? gapPadding}) =>
      _InsideLabelBorder(borderSide: borderSide ?? this.borderSide, borderRadius: borderRadius ?? this.borderRadius);

  @override
  _InsideLabelBorder scale(double t) =>
      _InsideLabelBorder(borderSide: borderSide.scale(t), borderRadius: borderRadius * t);

  /// No gap in the outline: the label never sits on it.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);
}
