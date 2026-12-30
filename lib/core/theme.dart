import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// What the member chose: system, light or dark. System follows the phone.
final themeMode = ValueNotifier<String>('system');
const themeModes = {'system': 'Same as phone', 'light': 'Light', 'dark': 'Dark'};

/// Colours from the approved design, with a dark set. Words like [card] and [ink] change with the
/// theme. The ones ending in Fill, and [navy], [gold] and [scrim], stay the same and carry white text.
class C {
  static bool isDark = false;
  static Color pick(int light, int dark) => Color(isDark ? dark : light);

  /// Behind the content: cards, bars, sheets and forms.
  static Color get card => pick(0xFFFFFFFF, 0xFF181D23);

  /// Between the cards.
  static Color get grey => pick(0xFFEFEFEC, 0xFF0D1014);
  static Color get ink => pick(0xFF1B1F24, 0xFFE8EAED);
  static Color get muted => pick(0xFF5A6270, 0xFFA7AFBA);
  static Color get line => pick(0xFFDCDCD8, 0xFF2C333B);
  static Color get border => pick(0xFF8A919C, 0xFF6E7783);
  static Color get disabled => pick(0xFFE3E4E6, 0xFF2B313A);
  static Color get blue => pick(0xFF0A5FB4, 0xFF74B5F5);
  static Color get navyInk => pick(0xFF083B73, 0xFFC4DFF9);
  static Color get tint => pick(0xFFE6F0FA, 0xFF1A2F45);
  static Color get teal => pick(0xFF0B6E63, 0xFF5CC9B8);
  static Color get tealTint => pick(0xFFE0F2EF, 0xFF11352F);
  static Color get tealInk => pick(0xFF084C45, 0xFFB4E9DF);
  static Color get brown => pick(0xFF9A4A00, 0xFFF2A65A);
  static Color get brownTint => pick(0xFFFDEFDB, 0xFF3A2914);
  static Color get red => pick(0xFFB8232A, 0xFFFF8F94);
  static Color get redTint => pick(0xFFFBE9EA, 0xFF43201F);

  static const blueFill = Color(0xFF0A5FB4);
  static const tealFill = Color(0xFF0B6E63);
  static const brownFill = Color(0xFF9A4A00);
  static const redFill = Color(0xFFB8232A);
  static const mutedFill = Color(0xFF5A6270);
  static const inkFixed = Color(0xFF1B1F24);
  static const navy = Color(0xFF083B73);
  static const navyDark = Color(0xFF021D42);
  static const gold = Color(0xFFFFB52E);
  static const scrim = Color(0xB3081424);
  static const night = LinearGradient(begin: Alignment(-.5, -1), end: Alignment(.5, 1), colors: [navy, navyDark]);

  /// The readable text colour for a fill, and the fill for a text colour.
  static Color text(Color fill) => fill == blueFill ? blue : fill == tealFill ? teal : fill == brownFill ? brown : fill == redFill ? red : fill;
  static Color fill(Color text) => text == blue ? blueFill : text == teal ? tealFill : text == brown ? brownFill : text == red ? redFill : text;
}

/// The phone's own bars on a normal page.
SystemUiOverlayStyle get pageBars => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: C.isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: C.isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: C.card,
      systemNavigationBarIconBrightness: C.isDark ? Brightness.light : Brightness.dark,
    );
const lightBars = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark, systemNavigationBarColor: C.navy, systemNavigationBarIconBrightness: Brightness.light);

ThemeData sutroTheme() {
  final base = TextStyle(fontFamily: 'AnekBangla', color: C.ink, height: 1.4);
  OutlineInputBorder b(Color c, [double w = 1.5]) => OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'AnekBangla',
    brightness: C.isDark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: C.card,
    colorScheme: ColorScheme.fromSeed(seedColor: C.blueFill, brightness: C.isDark ? Brightness.dark : Brightness.light, primary: C.blue, secondary: C.teal, error: C.red, surface: C.card, onSurface: C.ink),
    splashFactory: InkSparkle.splashFactory,
    textTheme: TextTheme(
      bodyLarge: base.copyWith(fontSize: 16),
      bodyMedium: base.copyWith(fontSize: 16),
      bodySmall: base.copyWith(fontSize: 14, color: C.muted),
      titleMedium: base.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      titleLarge: base.copyWith(fontSize: 19, fontWeight: FontWeight.w700),
    ),
    dividerColor: C.line,
    inputDecorationTheme: InputDecorationThemeData(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: base.copyWith(fontSize: 16, color: C.muted),
      errorStyle: base.copyWith(fontSize: 13, color: C.red),
      errorMaxLines: 3,
      border: b(C.border),
      enabledBorder: b(C.border),
      focusedBorder: b(C.blue, 2),
      errorBorder: b(C.red),
      focusedErrorBorder: b(C.red, 2),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: C.pick(0xFF1B1F24, 0xFF343C46), contentTextStyle: base.copyWith(color: Colors.white, fontSize: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: C.card, surfaceTintColor: C.card, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16)))),
  );
}
