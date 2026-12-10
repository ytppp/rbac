import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 设计语言沿用社区端（app/）的「旅行手账」配色：
/// 暖沙底 + 海岸青 + 日落珊瑚，卡片是偏米白的纸感色。
class AppColors {
  const AppColors._();

  static const page = Color(0xFFF6F3EC);
  static const card = Color(0xFFFFFDFA);
  static const line = Color(0xFFE7E0D3);
  static const ink1 = Color(0xFF20343A);
  static const ink2 = Color(0xFF5B6F74);
  static const ink3 = Color(0xFF8E9DA0);
  static const surface = Color(0xFFF1ECE2);

  static const primary = Color(0xFF0E7C86);
  static const primaryDark = Color(0xFF0B636B);
  static const primarySoft = Color(0xFFE8F4F4);

  static const accent = Color(0xFFF2795A);
  static const accentSoft = Color(0xFFFDECE5);

  static const shadow = Color(0x1A1C4448);
}

class AppGradients {
  const AppGradients._();

  /// 品牌渐变：海岸青由深到浅
  static const brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0E7C86), Color(0xFF3FA7A5), Color(0xFF7EC8D4)],
  );

  /// 首页横幅：深青压暗，保证文字可读
  static const hero = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xE8072632), Color(0x75213238), Color(0x14203238)],
  );
}

class AppRadius {
  const AppRadius._();

  static const card = 18.0;
  static const chip = 999.0;
  static const image = 14.0;
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      secondary: AppColors.accent,
      surface: AppColors.card,
      error: const Color(0xFFC0392B),
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.page,
    );

    final textTheme = base.textTheme
        .apply(bodyColor: AppColors.ink1, displayColor: AppColors.ink1)
        .copyWith(
          titleLarge: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.ink1,
            height: 1.3,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.ink1,
            height: 1.35,
          ),
          bodyMedium: const TextStyle(
            fontSize: 14,
            color: AppColors.ink2,
            height: 1.65,
          ),
          bodySmall: const TextStyle(
            fontSize: 12,
            color: AppColors.ink3,
            height: 1.4,
          ),
        );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.page,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.ink1,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: AppColors.ink1,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        hintStyle: const TextStyle(fontSize: 14, color: AppColors.ink3),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
        ),
        errorStyle: const TextStyle(fontSize: 12, color: Color(0xFFC0392B)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primary),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.line,
        thickness: 0.8,
        space: 0.8,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }
}
