import 'package:flutter/material.dart';

import 'ui/wb_home_page.dart';
import 'ui/wb_theme.dart';

/// 一键式 UI：选存档 → 生成报告 → 打开/分享。
/// 同一套代码：Windows 桌面版 + Android 手机版（CI 分别构建）。
/// Android 的 sqlite3 动态库由依赖 sqlite3_flutter_libs 自动打包，无需手动初始化。
void main() => runApp(const WbReportApp());

class WbReportApp extends StatelessWidget {
  const WbReportApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WorldBox 存档报告',
      debugShowCheckedModeBanner: false,
      // Windows 用微软雅黑；Android 用系统默认中文字体
      theme: WbTheme.dark(fontFamily: wbIsAndroid ? null : 'Microsoft YaHei'),
      home: const WbHomePage(),
    );
  }
}
