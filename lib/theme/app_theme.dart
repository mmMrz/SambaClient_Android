import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Deep "operations room" palette: inky navy surfaces, warm amber signal,
/// clinical mono numerals. Deliberately not a stock Material blue.
abstract final class AppColors {
  static const bg = Color(0xFF080B10);
  static const bgLift = Color(0xFF0D131B);
  static const surface = Color(0xFF121A24);
  static const surfaceHigh = Color(0xFF18222E);
  static const surfaceRaised = Color(0xFF1E2A38);
  static const line = Color(0xFF253344);
  static const lineSoft = Color(0x14FFFFFF);
  static const text = Color(0xFFEAF1F9);
  static const textSoft = Color(0xFFB2C0D0);
  static const muted = Color(0xFF7C8DA3);
  static const amber = Color(0xFFF2B65A);
  static const amberInk = Color(0xFF1C1305);
  static const teal = Color(0xFF59D2C4);
  static const blue = Color(0xFF7DB8FF);
  static const violet = Color(0xFFB9A2FF);
  static const danger = Color(0xFFF0786F);
  static const green = Color(0xFF7BD88F);
}

abstract final class AppText {
  static const eyebrow = TextStyle(
    fontFamily: 'monospace',
    fontSize: 10.5,
    height: 1.2,
    letterSpacing: 2.4,
    fontWeight: FontWeight.w600,
    color: AppColors.amber,
  );

  static const mono = TextStyle(
    fontFamily: 'monospace',
    fontSize: 11.5,
    height: 1.35,
    letterSpacing: 0.2,
    color: AppColors.muted,
  );

  static const monoStrong = TextStyle(
    fontFamily: 'monospace',
    fontSize: 12.5,
    height: 1.3,
    letterSpacing: 0.2,
    fontWeight: FontWeight.w600,
    color: AppColors.textSoft,
  );
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.amber,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.amber,
    onPrimary: AppColors.amberInk,
    secondary: AppColors.teal,
    onSecondary: const Color(0xFF04201D),
    surface: AppColors.surface,
    onSurface: AppColors.text,
    surfaceContainerHighest: AppColors.surfaceHigh,
    outline: AppColors.line,
    outlineVariant: AppColors.line,
    error: AppColors.danger,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
  );

  final textTheme = base.textTheme
      .apply(bodyColor: AppColors.text, displayColor: AppColors.text)
      .copyWith(
        displayLarge: const TextStyle(
          fontSize: 42,
          height: 1.02,
          letterSpacing: -1.4,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
        headlineMedium: const TextStyle(
          fontSize: 26,
          height: 1.15,
          letterSpacing: -0.6,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
        headlineSmall: const TextStyle(
          fontSize: 21,
          height: 1.2,
          letterSpacing: -0.3,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
        titleLarge: const TextStyle(
          fontSize: 18,
          height: 1.25,
          letterSpacing: -0.2,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
        titleMedium: const TextStyle(
          fontSize: 15,
          height: 1.3,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
        bodyLarge: const TextStyle(
          fontSize: 15,
          height: 1.45,
          color: AppColors.text,
        ),
        bodyMedium: const TextStyle(
          fontSize: 13.5,
          height: 1.5,
          color: AppColors.textSoft,
        ),
        bodySmall: const TextStyle(
          fontSize: 12,
          height: 1.4,
          color: AppColors.muted,
        ),
        labelLarge: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      );

  const inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
    borderSide: BorderSide(color: AppColors.line),
  );

  return base.copyWith(
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.text,
      elevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.bg,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceHigh,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      labelStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
      floatingLabelStyle: const TextStyle(color: AppColors.amber),
      hintStyle: TextStyle(
        color: AppColors.muted.withValues(alpha: 0.75),
        fontSize: 14,
      ),
      prefixIconColor: AppColors.muted,
      suffixIconColor: AppColors.muted,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.amber, width: 1.4),
      ),
      errorBorder: inputBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: inputBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
      ),
      errorStyle: const TextStyle(color: AppColors.danger, fontSize: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.amber,
        foregroundColor: AppColors.amberInk,
        disabledBackgroundColor: AppColors.surfaceRaised,
        disabledForegroundColor: AppColors.muted,
        minimumSize: const Size(48, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.amber,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: AppColors.textSoft,
        minimumSize: const Size(44, 44),
        highlightColor: AppColors.amber.withValues(alpha: 0.10),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surfaceRaised,
      contentTextStyle: const TextStyle(
        color: AppColors.text,
        fontSize: 13,
        height: 1.35,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      elevation: 0,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.line),
      ),
      titleTextStyle: const TextStyle(
        color: AppColors.text,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: const TextStyle(
        color: AppColors.textSoft,
        fontSize: 14,
        height: 1.5,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppColors.surfaceHigh,
      modalBarrierColor: Color(0xB3060A0F),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.lineSoft, space: 1),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.amber,
      linearTrackColor: AppColors.surfaceRaised,
      circularTrackColor: AppColors.surfaceRaised,
      borderRadius: BorderRadius.all(Radius.circular(8)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      textStyle: const TextStyle(color: AppColors.text, fontSize: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.amberInk
            : AppColors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.amber
            : AppColors.surfaceRaised,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      textStyle: const TextStyle(color: AppColors.text, fontSize: 12),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(AppColors.line),
      thickness: const WidgetStatePropertyAll(3),
    ),
  );
}
