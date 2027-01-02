import 'package:flutter/material.dart';

/// ---------------------------------------------------------------------------
/// WorldBox 存档报告生成器 · 深色现代主题
///
/// 设计令牌集中在这一份文件里：颜色、圆角、间距、渐变。
/// 组件库（wb_components.dart）与图表（wb_charts.dart）都只引用这里的令牌，
/// 换肤时改一处即可。
/// ---------------------------------------------------------------------------

class WbColors {
  WbColors._();

  // 画布与表面
  static const canvas = Color(0xFF080B11);
  static const surface = Color(0xFF111823);
  static const surfaceAlt = Color(0xFF18202C);
  static const surfaceHi = Color(0xFF1E2836);
  static const stroke = Color(0xFF243043);
  static const strokeSoft = Color(0xFF1B2431);

  // 文字
  static const textPrimary = Color(0xFFE9EEF6);
  static const textSecondary = Color(0xFF9AA8BD);
  static const textMuted = Color(0xFF66758C);

  // 品牌与状态
  static const brand = Color(0xFF4F8CFF);
  static const brandAlt = Color(0xFF8B5CF6);
  static const success = Color(0xFF34D399);
  static const warning = Color(0xFFF5A524);
  static const danger = Color(0xFFF4636B);
  static const info = Color(0xFF38BDF8);

  /// 图表色板（与导出报告里的 SVG 保持一致）。
  static const chart = <Color>[
    Color(0xFF4F8CFF), Color(0xFF8B5CF6), Color(0xFFF59E0B), Color(0xFF10B981),
    Color(0xFFEF4444), Color(0xFF06B6D4), Color(0xFFEC4899), Color(0xFF84CC16),
    Color(0xFFF97316), Color(0xFF6366F1), Color(0xFF14B8A6), Color(0xFFA855F7),
  ];
}

class WbRadii {
  WbRadii._();
  static const card = 20.0;
  static const inner = 14.0;
  static const control = 12.0;
  static const pill = 999.0;
}

class WbSpace {
  WbSpace._();
  static const xs = 6.0;
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

class WbGradients {
  WbGradients._();
  static const brand = LinearGradient(
    colors: <Color>[WbColors.brand, WbColors.brandAlt],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const success = LinearGradient(
    colors: <Color>[Color(0xFF10B981), WbColors.success],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const surface = LinearGradient(
    colors: <Color>[Color(0xFF141C27), Color(0xFF0F151E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const canvas = LinearGradient(
    colors: <Color>[Color(0xFF0B1018), WbColors.canvas],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}

/// 颜色透明度（withOpacity 在新版本被标记弃用，这里统一走 withAlpha；
/// 不能叫 alpha——会与 Color 自身已弃用的 alpha 取值器冲突）。
extension WbColorAlpha on Color {
  Color al(double value) => withAlpha((value.clamp(0.0, 1.0) * 255).round());
}

class WbTheme {
  WbTheme._();

  static const List<String> fontFallback = <String>[
    'Microsoft YaHei',
    'PingFang SC',
    'Noto Sans CJK SC',
    'Segoe UI',
  ];

  /// 深色主题。[fontFamily] 传 'Microsoft YaHei'（Windows），Android 传 null 用系统字体。
  static ThemeData dark({String? fontFamily}) {
    const ColorScheme scheme = ColorScheme.dark(
      primary: WbColors.brand,
      onPrimary: Colors.white,
      secondary: WbColors.brandAlt,
      onSecondary: Colors.white,
      surface: WbColors.surface,
      onSurface: WbColors.textPrimary,
      error: WbColors.danger,
      onError: Colors.white,
      outline: WbColors.stroke,
    );

    final ThemeData base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      scaffoldBackgroundColor: WbColors.canvas,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    final TextTheme text = base.textTheme.copyWith(
      displaySmall: base.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5, color: WbColors.textPrimary),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3, color: WbColors.textPrimary),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, color: WbColors.textPrimary),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: WbColors.textPrimary),
      titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600, color: WbColors.textSecondary),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(color: WbColors.textPrimary, height: 1.5),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(color: WbColors.textSecondary, height: 1.5),
      bodySmall: base.textTheme.bodySmall?.copyWith(color: WbColors.textMuted, height: 1.45),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      labelMedium: base.textTheme.labelMedium?.copyWith(color: WbColors.textSecondary),
      labelSmall: base.textTheme.labelSmall?.copyWith(color: WbColors.textMuted),
    );

    return base.copyWith(
      textTheme: text,
      primaryTextTheme: text,
      iconTheme: const IconThemeData(color: WbColors.textSecondary, size: 20),
      dividerTheme: const DividerThemeData(color: WbColors.strokeSoft, space: 1, thickness: 1),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: WbColors.surfaceHi,
          borderRadius: BorderRadius.circular(WbRadii.inner),
          border: Border.all(color: WbColors.stroke),
        ),
        textStyle: const TextStyle(color: WbColors.textPrimary, fontSize: 12),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: WbColors.brand,
        linearTrackColor: WbColors.strokeSoft,
        circularTrackColor: WbColors.strokeSoft,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: WbColors.surfaceHi,
        contentTextStyle: const TextStyle(color: WbColors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(WbRadii.inner)),
      ),
    );
  }
}
