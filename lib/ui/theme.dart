import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFFF3F5F9);
  static const card = Colors.white;
  static const ink = Color(0xFF1B2434);
  static const sub = Color(0xFF64748B);
  static const faint = Color(0xFF94A3B8);
  static const line = Color(0xFFE4E9F0);
  static const primary = Color(0xFF2563EB);
  static const primarySoft = Color(0xFFEAF1FF);
  static const green = Color(0xFF0F8A5F);
  static const greenSoft = Color(0xFFE6F6EF);
  static const amber = Color(0xFFB45309);
  static const amberSoft = Color(0xFFFEF3DC);
  static const red = Color(0xFFC92A2A);
  static const redSoft = Color(0xFFFDECEC);
  static const purple = Color(0xFF6D4AE0);
  static const purpleSoft = Color(0xFFF0ECFF);
  static const soft = Color(0xFFF1F4F9);
}

ThemeData buildAppTheme() {
  final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: AppColors.ink,
    error: AppColors.red,
    outline: AppColors.line,
    outlineVariant: AppColors.line,
  );
  final radius10 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  final tt = base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);
  final btnText = tt.labelLarge?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600);
  final outBtnText = tt.labelLarge?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w500);

  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c, width: w),
      );

  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    dividerColor: AppColors.line,
    splashFactory: InkRipple.splashFactory,
    textTheme: tt,
    iconTheme: const IconThemeData(color: AppColors.sub, size: 20),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: const TextStyle(color: AppColors.faint, fontSize: 13.5),
      labelStyle: const TextStyle(color: AppColors.sub, fontSize: 13),
      floatingLabelStyle: const TextStyle(color: AppColors.primary, fontSize: 13),
      border: border(AppColors.line),
      enabledBorder: border(AppColors.line),
      focusedBorder: border(AppColors.primary, 1.5),
      errorBorder: border(AppColors.red),
      focusedErrorBorder: border(AppColors.red, 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFBFD0F5),
        disabledForegroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        textStyle: btnText,
        shape: radius10,
        minimumSize: const Size(0, 40),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        textStyle: outBtnText,
        shape: radius10,
        minimumSize: const Size(0, 40),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: outBtnText,
        shape: radius10,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: tt.titleLarge?.copyWith(
          fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.ink),
      contentTextStyle: tt.bodyMedium?.copyWith(fontSize: 13.5, color: AppColors.ink),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.line),
      ),
      textStyle: tt.bodyMedium?.copyWith(fontSize: 13.5, color: AppColors.ink),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: const Color(0xFF1F2937),
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: const TextStyle(fontSize: 12, color: Colors.white),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF1F2937),
      contentTextStyle: tt.bodyMedium?.copyWith(fontSize: 13.5, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      width: 420,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AppColors.primarySoft,
      side: const BorderSide(color: AppColors.line),
      labelStyle: tt.labelMedium?.copyWith(fontSize: 12.5, color: AppColors.sub),
      secondaryLabelStyle: tt.labelMedium?.copyWith(
          fontSize: 12.5, color: AppColors.primary, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      showCheckmark: false,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbVisibility: WidgetStateProperty.all(false),
      thickness: WidgetStateProperty.all(8),
      radius: const Radius.circular(8),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: Color(0xFFE8EDF6),
    ),
  );
}
