import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Colours from the approved design.
class C {
  static const blue = Color(0xFF0A5FB4);
  static const navy = Color(0xFF083B73);
  static const navyDark = Color(0xFF021D42);
  static const ink = Color(0xFF1B1F24);
  static const muted = Color(0xFF5A6270);
  static const line = Color(0xFFDCDCD8);
  static const grey = Color(0xFFEFEFEC);
  static const tint = Color(0xFFE6F0FA);
  static const teal = Color(0xFF0B6E63);
  static const tealTint = Color(0xFFE0F2EF);
  static const tealInk = Color(0xFF084C45);
  static const brown = Color(0xFF9A4A00);
  static const brownTint = Color(0xFFFDEFDB);
  static const red = Color(0xFFB8232A);
  static const redTint = Color(0xFFFBE9EA);
  static const gold = Color(0xFFFFB52E);
  static const border = Color(0xFF8A919C);
  static const disabled = Color(0xFFE3E4E6);
  static const scrim = Color(0xB3081424);
  static const night = LinearGradient(begin: Alignment(-.5, -1), end: Alignment(.5, 1), colors: [navy, navyDark]);
}

const darkBars = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light, systemNavigationBarColor: Colors.white, systemNavigationBarIconBrightness: Brightness.dark);
const lightBars = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark, systemNavigationBarColor: C.navy, systemNavigationBarIconBrightness: Brightness.light);

ThemeData sutroTheme() {
  const base = TextStyle(fontFamily: 'AnekBangla', color: C.ink, height: 1.4);
  OutlineInputBorder b(Color c, [double w = 1.5]) => OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'AnekBangla',
    scaffoldBackgroundColor: Colors.white,
    colorScheme: ColorScheme.fromSeed(seedColor: C.blue, primary: C.blue, secondary: C.teal, error: C.red, surface: Colors.white, onSurface: C.ink),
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
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: C.ink, contentTextStyle: base.copyWith(color: Colors.white, fontSize: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16)))),
  );
}
