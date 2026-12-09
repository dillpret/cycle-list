import 'package:flutter/material.dart';

/// One Catppuccin flavour (https://catppuccin.com/palette). Latte is the
/// light theme and Mocha the dark theme (DESIGN-01).
class Flavor {
  const Flavor({
    required this.brightness,
    required this.accents,
    required this.text,
    required this.subtext1,
    required this.subtext0,
    required this.overlay0,
    required this.surface2,
    required this.surface1,
    required this.surface0,
    required this.base,
    required this.mantle,
    required this.crust,
    required this.mauve,
    required this.red,
    required this.green,
  });

  final Brightness brightness;

  /// The 14 accent colours in palette order (DESIGN-03).
  final List<Color> accents;
  final Color text,
      subtext1,
      subtext0,
      overlay0,
      surface2,
      surface1,
      surface0,
      base,
      mantle,
      crust,
      mauve,
      red,
      green;

  static const latte = Flavor(
    brightness: Brightness.light,
    accents: [
      Color(0xFFDC8A78), // rosewater
      Color(0xFFDD7878), // flamingo
      Color(0xFFEA76CB), // pink
      Color(0xFF8839EF), // mauve
      Color(0xFFD20F39), // red
      Color(0xFFE64553), // maroon
      Color(0xFFFE640B), // peach
      Color(0xFFDF8E1D), // yellow
      Color(0xFF40A02B), // green
      Color(0xFF179299), // teal
      Color(0xFF04A5E5), // sky
      Color(0xFF209FB5), // sapphire
      Color(0xFF1E66F5), // blue
      Color(0xFF7287FD), // lavender
    ],
    text: Color(0xFF4C4F69),
    subtext1: Color(0xFF5C5F77),
    subtext0: Color(0xFF6C6F85),
    overlay0: Color(0xFF9CA0B0),
    surface2: Color(0xFFACB0BE),
    surface1: Color(0xFFBCC0CC),
    surface0: Color(0xFFCCD0DA),
    base: Color(0xFFEFF1F5),
    mantle: Color(0xFFE6E9EF),
    crust: Color(0xFFDCE0E8),
    mauve: Color(0xFF8839EF),
    red: Color(0xFFD20F39),
    green: Color(0xFF40A02B),
  );

  static const mocha = Flavor(
    brightness: Brightness.dark,
    accents: [
      Color(0xFFF5E0DC), // rosewater
      Color(0xFFF2CDCD), // flamingo
      Color(0xFFF5C2E7), // pink
      Color(0xFFCBA6F7), // mauve
      Color(0xFFF38BA8), // red
      Color(0xFFEBA0AC), // maroon
      Color(0xFFFAB387), // peach
      Color(0xFFF9E2AF), // yellow
      Color(0xFFA6E3A1), // green
      Color(0xFF94E2D5), // teal
      Color(0xFF89DCEB), // sky
      Color(0xFF74C7EC), // sapphire
      Color(0xFF89B4FA), // blue
      Color(0xFFB4BEFE), // lavender
    ],
    text: Color(0xFFCDD6F4),
    subtext1: Color(0xFFBAC2DE),
    subtext0: Color(0xFFA6ADC8),
    overlay0: Color(0xFF6C7086),
    surface2: Color(0xFF585B70),
    surface1: Color(0xFF45475A),
    surface0: Color(0xFF313244),
    base: Color(0xFF1E1E2E),
    mantle: Color(0xFF181825),
    crust: Color(0xFF11111B),
    mauve: Color(0xFFCBA6F7),
    red: Color(0xFFF38BA8),
    green: Color(0xFFA6E3A1),
  );

  static Flavor of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? mocha : latte;

  /// Text drawn on top of an accent fill. Latte accents are dark enough for
  /// light text; Mocha accents are pastel and need dark text.
  Color get onAccent => brightness == Brightness.dark ? crust : base;

  /// The colour of a list, chosen from its ID so it never changes when lists
  /// are renamed or reordered (DESIGN-03).
  Color accentFor(String listId) {
    var h = 0;
    for (final unit in listId.codeUnits) {
      h = (h * 31 + unit) & 0x7fffffff;
    }
    return accents[h % accents.length];
  }
}

const displayFont = 'Bricolage';
const bodyFont = 'Atkinson';

/// Builds the app theme for a flavour (DESIGN-01, DESIGN-02).
ThemeData buildTheme(Flavor f) {
  final scheme = ColorScheme(
    brightness: f.brightness,
    primary: f.mauve,
    onPrimary: f.onAccent,
    primaryContainer: f.surface0,
    onPrimaryContainer: f.text,
    secondary: f.surface1,
    onSecondary: f.text,
    secondaryContainer: f.surface0,
    onSecondaryContainer: f.text,
    tertiary: f.green,
    onTertiary: f.onAccent,
    error: f.red,
    onError: f.onAccent,
    surface: f.base,
    onSurface: f.text,
    onSurfaceVariant: f.subtext0,
    surfaceContainerLowest: f.base,
    surfaceContainerLow: f.mantle,
    surfaceContainer: f.mantle,
    surfaceContainerHigh: f.crust,
    surfaceContainerHighest: f.surface0,
    outline: f.surface2,
    outlineVariant: f.surface0,
    inverseSurface: f.text,
    onInverseSurface: f.base,
    inversePrimary: f.mauve,
    shadow: f.crust,
    scrim: f.crust,
  );

  TextStyle display(double size, FontWeight w, {double? height}) => TextStyle(
        fontFamily: displayFont,
        fontSize: size,
        fontWeight: w,
        height: height,
        color: f.text,
        letterSpacing: size >= 28 ? -0.6 : -0.1,
      );
  TextStyle body(double size, {FontWeight w = FontWeight.w400}) => TextStyle(
        fontFamily: bodyFont,
        fontSize: size,
        fontWeight: w,
        height: 1.45,
        color: f.text,
      );

  // Type scale: 12 / 14 / 16 / 20 / 24 / 36, a 1.25-ish progression.
  final textTheme = TextTheme(
    displaySmall: display(36, FontWeight.w800, height: 1.08),
    headlineSmall: display(24, FontWeight.w700, height: 1.2),
    titleLarge: display(20, FontWeight.w700, height: 1.25),
    titleMedium: display(16, FontWeight.w700, height: 1.3),
    titleSmall: body(14, w: FontWeight.w700),
    bodyLarge: body(16),
    bodyMedium: body(14),
    bodySmall: body(12).copyWith(color: f.subtext0),
    labelLarge: body(15, w: FontWeight.w700),
    labelMedium: body(12, w: FontWeight.w700),
    labelSmall: body(11, w: FontWeight.w700),
  );

  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: bodyFont,
    textTheme: textTheme,
    scaffoldBackgroundColor: f.base,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: f.base,
      foregroundColor: f.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: display(20, FontWeight.w700),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: f.mantle,
      surfaceTintColor: Colors.transparent,
      indicatorColor: f.surface0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => body(12,
              w: s.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w400)
          .copyWith(
              color: s.contains(WidgetState.selected) ? f.text : f.subtext0)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? f.text : f.subtext0)),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: f.mantle,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titleTextStyle: display(20, FontWeight.w700),
      contentTextStyle: body(15).copyWith(color: f.subtext1),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: f.mantle,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: f.surface2,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: f.mantle,
      surfaceTintColor: Colors.transparent,
      shape: shape,
      textStyle: body(15),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: f.text,
      contentTextStyle: body(14).copyWith(color: f.base),
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: f.base,
      hintStyle: body(16).copyWith(color: f.overlay0),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: f.surface1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: f.surface1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: f.mauve, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: shape,
        textStyle: body(16, w: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: f.text,
        iconColor: f.subtext1,
        textStyle: body(15, w: FontWeight.w700),
        shape: shape,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: f.subtext0),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    dividerTheme: DividerThemeData(color: f.surface0, thickness: 1, space: 1),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: f.mauve,
      selectionColor: f.mauve.withValues(alpha: 0.3),
      selectionHandleColor: f.mauve,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: f.mauve),
  );
}
