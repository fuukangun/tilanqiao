import 'package:flutter/material.dart';

/// 视觉稿 v0.1 的设计变量，与 ui-mockup.html 的 :root 一一对应。
class AppColors {
  // 浅色
  static const bg = Color(0xFFF4F6FA);
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF18212F);
  static const muted = Color(0xFF8792A2);
  static const line = Color(0xFFE8ECF2);
  static const surface = Color(0xFFF7F9FC);
  static const brand = Color(0xFF3B6EF6);
  static const brandSoft = Color(0xFFEAF0FF);
  static const exp = Color(0xFFE24B4A);
  static const expBg = Color(0xFFFDECEC);
  static const inc = Color(0xFF12A150);
  static const incBg = Color(0xFFE7F7EE);
  static const ghostLine = Color(0xFFF3C9C9);

  // 分类色板
  static const amber = Color(0xFFBA7517);
  static const purple = Color(0xFF7F77DD);
  static const teal = Color(0xFF0F6E56);
  static const pink = Color(0xFFD4537E);
  static const blue = Color(0xFF378ADD);
  static const gray = Color(0xFF888780);

  // 深色
  static const darkBg = Color(0xFF0F1420);
  static const darkCard = Color(0xFF18202E);
  static const darkInk = Color(0xFFE9EDF4);
  static const darkMuted = Color(0xFF8E9AAB);
  static const darkLine = Color(0xFF27313F);
  static const darkSurface = Color(0xFF1E2836);
}

class AppRadius {
  static const tile = 12.0;
  static const tileSmall = 10.0;
  static const card = 16.0;
  static const button = 14.0;
  static const buttonSmall = 12.0;
  static const sheet = 22.0;
  static const dialog = 18.0;
  static const chip = 999.0;
}

/// 根据当前亮暗模式取语义色。
class AppPalette {
  final bool isDark;

  const AppPalette(this.isDark);

  static AppPalette of(BuildContext context) =>
      AppPalette(Theme.of(context).brightness == Brightness.dark);

  Color get bg => isDark ? AppColors.darkBg : AppColors.bg;
  Color get card => isDark ? AppColors.darkCard : AppColors.card;
  Color get ink => isDark ? AppColors.darkInk : AppColors.ink;
  Color get muted => isDark ? AppColors.darkMuted : AppColors.muted;
  Color get line => isDark ? AppColors.darkLine : AppColors.line;
  Color get surface => isDark ? AppColors.darkSurface : AppColors.surface;
  Color get brand => AppColors.brand;
  Color get brandSoft => isDark ? const Color(0xFF1D2A4A) : AppColors.brandSoft;
  Color get exp => isDark ? const Color(0xFFF0736F) : AppColors.exp;
  Color get expBg => isDark ? const Color(0xFF3A2224) : AppColors.expBg;
  Color get inc => isDark ? const Color(0xFF3FBF7F) : AppColors.inc;
  Color get incBg => isDark ? const Color(0xFF16301F) : AppColors.incBg;

  /// 接近上限（80% ～ 100%）用的琥珀。
  Color get warn => isDark ? const Color(0xFFE0A33A) : AppColors.amber;
  Color get warnSoft =>
      isDark ? const Color(0xFF2E2415) : const Color(0xFFFFFBF2);
  Color get warnLine =>
      isDark ? const Color(0xFF4A3A1E) : const Color(0xFFF3E1BC);

  /// 超支态的浅红底与描边。
  Color get overSoft =>
      isDark ? const Color(0xFF33201F) : const Color(0xFFFEF5F5);
  Color get overLine =>
      isDark ? const Color(0xFF4E2A28) : const Color(0xFFF6D2D2);

  /// 趋势图：预算底柱 / 无预算柱。
  Color get trendBudgetBg =>
      isDark ? const Color(0xFF2A3444) : const Color(0xFFE3EAF7);
  Color get trendNoBudget =>
      isDark ? const Color(0xFF5A6779) : const Color(0xFFB4BECB);

  /// 分类图标的底色：浅色用 12% 透明，深色用 20%。
  Color tileBg(Color color) => color.withValues(alpha: isDark ? 0.22 : 0.12);
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final palette = AppPalette(isDark);

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: brightness,
    ).copyWith(
      primary: AppColors.brand,
      surface: palette.card,
      onSurface: palette.ink,
      error: palette.exp,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.bg,
      canvasColor: palette.bg,
      dividerColor: palette.line,
      splashFactory: InkSparkle.splashFactory,
      textTheme: _textTheme(palette),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: palette.ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: palette.ink,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: palette.line, width: 0.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.ink,
          side: BorderSide(color: palette.line),
          minimumSize: const Size.fromHeight(44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.brand,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        isDense: true,
        hintStyle: TextStyle(color: palette.muted, fontSize: 13),
        labelStyle: TextStyle(color: palette.muted, fontSize: 12),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: UnderlineInputBorder(
          borderSide: BorderSide(color: palette.line),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: palette.line),
        ),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: AppColors.brand, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.card,
        selectedColor: palette.brandSoft,
        side: BorderSide(color: palette.line),
        labelStyle: TextStyle(fontSize: 11, color: palette.ink),
        secondaryLabelStyle: const TextStyle(
          fontSize: 11,
          color: AppColors.brand,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.ink,
        contentTextStyle: TextStyle(color: palette.card, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 0),
        iconColor: palette.muted,
        textColor: palette.ink,
      ),
    );
  }

  static TextTheme _textTheme(AppPalette palette) {
    return TextTheme(
      headlineSmall: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: palette.ink,
        letterSpacing: -0.2,
        height: 1.3,
      ),
      titleLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: palette.ink,
        height: 1.3,
      ),
      titleMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: palette.ink,
        height: 1.4,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: palette.ink,
        height: 1.4,
      ),
      bodyMedium: TextStyle(
        fontSize: 13,
        color: palette.ink,
        height: 1.5,
      ),
      bodySmall: TextStyle(
        fontSize: 11,
        color: palette.muted,
        height: 1.5,
      ),
      labelSmall: TextStyle(
        fontSize: 10,
        color: palette.muted,
        height: 1.4,
      ),
    );
  }
}
