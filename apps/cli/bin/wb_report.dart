// 一键生成存档报告。
//   dart run bin/wb_report.dart <存档目录或文件...> [--out 输出目录] [--skip politics,wars] [--theme dark|light|auto]
// 输出：<目录>/<存档名>/报告.html、报告.md、assets/*.svg
import 'dart:io';

import 'package:wb_analysis/wb_analysis.dart';
import 'package:wb_decoder/wb_decoder.dart';
import 'package:wb_model/wb_model.dart';
import 'package:wb_render/wb_render.dart';

void main(List<String> args) async {
  final inputs = <String>[];
  String? out;
  var theme = 'dark';
  final skip = <String>{};
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (a == '--out') {
      out = args[++i];
    } else if (a == '--skip') {
      skip.addAll(args[++i].split(','));
    } else if (a == '--theme') {
      theme = args[++i];
    } else {
      inputs.add(a);
    }
  }
  if (inputs.isEmpty) {
    stderr.writeln('用法：dart run bin/wb_report.dart <存档目录或文件...> [--out 目录] [--skip politics,wars,...] [--theme dark|light|auto]');
    exit(2);
  }
  final bundles = SaveBundle.resolve(inputs);
  if (bundles.isEmpty) {
    stderr.writeln('未找到可配对的存档（需要 *_map.wbox|wbax 与 *_map_stats.s3db，按导出时间聚类，同簇多档时按文件夹或年份配对）');
    exit(2);
  }
  stdout.writeln('发现 ${bundles.length} 个存档');
  var failed = 0;
  final usedDirs = <String>{};
  for (final b in bundles) {
    final t0 = DateTime.now();
    try {
      final s = WorldSnapshot.load(b);
      var base = safe('${b.label}·${s.year}年');
      var name = base;
      for (var i = 2; !usedDirs.add(name); i++) {
        name = '${base}_$i';
      }
      final dir = Directory('${out ?? 'report'}/$name')..createSync(recursive: true);
      final chapters = buildChapters(s, skip: skip);
      final report = Report(title: '世界报告 · ${s.year} 年', generatedAt: DateTime.now(), year: s.year, chapters: chapters, snapshotLabel: '${b.label}（${s.year} 年，人口 ${s.population}）', highlights: reportHighlights(s));
      File('${dir.path}/报告.html').writeAsStringSync(HtmlRender.reportHtml(report, s, theme: theme));
      final (md, _) = HtmlRender.reportMarkdown(report, s, dir);
      File('${dir.path}/报告.md').writeAsStringSync(md);
      s.close();
      stdout.writeln('✓ ${b.label}（${s.year} 年） → ${dir.path}  (${DateTime.now().difference(t0).inMilliseconds} ms)');
    } catch (e, st) {
      failed++;
      stderr.writeln('✗ ${b.label}: $e\n$st');
    }
  }
  exit(failed == 0 ? 0 : 1);
}

String safe(String s) => s.replaceAll(RegExp(r'[^0-9A-Za-z一-龥._-]'), '_');
