import 'package:flutter/material.dart';

/// 一套主题色：主色 + 渐变深色 + 浅色底。
class AppPalette {
  final String key;
  final String name;
  final Color primary;
  final Color primaryDark;
  final Color primarySoft;

  const AppPalette({
    required this.key,
    required this.name,
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
  });

  LinearGradient get gradient => LinearGradient(
        colors: [primary, primaryDark],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
}

const kAppPalettes = <AppPalette>[
  AppPalette(
      key: 'blue',
      name: '靛蓝',
      primary: Color(0xFF2F6BFF),
      primaryDark: Color(0xFF1E3A8A),
      primarySoft: Color(0xFFEAF1FF)),
  AppPalette(
      key: 'teal',
      name: '青碧',
      primary: Color(0xFF0C8C7E),
      primaryDark: Color(0xFF115E59),
      primarySoft: Color(0xFFE0F5F1)),
  AppPalette(
      key: 'violet',
      name: '紫藤',
      primary: Color(0xFF7546E8),
      primaryDark: Color(0xFF4C1D95),
      primarySoft: Color(0xFFEFE9FF)),
  AppPalette(
      key: 'rose',
      name: '玫瑰',
      primary: Color(0xFFD6336C),
      primaryDark: Color(0xFF9D174D),
      primarySoft: Color(0xFFFDE8F0)),
  AppPalette(
      key: 'amber',
      name: '琥珀',
      primary: Color(0xFFC85A12),
      primaryDark: Color(0xFF7C2D12),
      primarySoft: Color(0xFFFDF0DE)),
  AppPalette(
      key: 'slate',
      name: '石墨',
      primary: Color(0xFF44546B),
      primaryDark: Color(0xFF0F172A),
      primarySoft: Color(0xFFE9EEF6)),
];

class AppColors {
  static AppPalette _active = kAppPalettes.first;

  static AppPalette get palette => _active;

  /// 按 key 切换主题色；未知 key 回落到靛蓝。
  static void usePalette(String key) {
    _active = kAppPalettes.firstWhere(
      (p) => p.key == key,
      orElse: () => kAppPalettes.first,
    );
  }

  static Color get primary => _active.primary;
  static Color get primaryDark => _active.primaryDark;
  static Color get primarySoft => _active.primarySoft;
  static LinearGradient get gradient => _active.gradient;

  static const bg = Color(0xFFF3F5FA);
  static const card = Colors.white;
  static const ink = Color(0xFF18202F);
  static const sub = Color(0xFF5F6B7D);
  static const faint = Color(0xFF8D99AC);
  static const line = Color(0xFFE5EAF1);
  static const green = Color(0xFF0E8A60);
  static const greenSoft = Color(0xFFE4F6EE);
  static const amber = Color(0xFFB45309);
  static const amberSoft = Color(0xFFFEF2DB);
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
  final radius12 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final tt = base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);
  final btnText = tt.labelLarge?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600);
  final outBtnText = tt.labelLarge?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w500);

  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w),
      );

  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    dividerColor: AppColors.line,
    splashFactory: InkSparkle.splashFactory,
    textTheme: tt,
    iconTheme: const IconThemeData(color: AppColors.sub, size: 20),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF8FAFD),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      hintStyle: const TextStyle(color: AppColors.faint, fontSize: 13.5),
      labelStyle: const TextStyle(color: AppColors.sub, fontSize: 13),
      floatingLabelStyle: TextStyle(color: AppColors.primary, fontSize: 13),
      border: border(AppColors.line),
      enabledBorder: border(AppColors.line),
      focusedBorder: border(AppColors.primary, 1.6),
      errorBorder: border(AppColors.red),
      focusedErrorBorder: border(AppColors.red, 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.primary.withOpacity(0.35),
        disabledForegroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        textStyle: btnText,
        shape: radius12,
        minimumSize: const Size(0, 42),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        textStyle: outBtnText,
        shape: radius12,
        minimumSize: const Size(0, 42),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: outBtnText,
        shape: radius12,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 24,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: tt.titleLarge?.copyWith(
          fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink),
      contentTextStyle: tt.bodyMedium?.copyWith(fontSize: 13.5, color: AppColors.ink),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 10,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: const Color(0xFFE8EDF6),
    ),
  );
}
