// 导出报告主题 CSS 到 docs/preview/report_theme.css（供预览页 report.html 使用）。
//   cd apps/cli && dart run bin/export_theme.dart
import 'dart:io';

import 'package:wb_render/wb_render.dart';

void main() {
  final out = File('../../docs/preview/report_theme.css')..writeAsStringSync(reportThemeCss);
  stdout.writeln('已导出 ${out.path}（${reportThemeCss.length} 字节）');
}
