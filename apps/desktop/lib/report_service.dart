import 'dart:io';
import 'dart:isolate';

import 'package:wb_analysis/wb_analysis.dart';
import 'package:wb_decoder/wb_decoder.dart';
import 'package:wb_model/wb_model.dart';
import 'package:wb_render/wb_render.dart';

/// 报告生成服务：与命令行、未来的手机端共用同一套内核。
/// 生成逻辑放 Isolate，UI 不卡。
class ReportService {
  ReportService._();

  static Future<List<SaveBundle>> resolve(List<String> paths) => Isolate.run(() => SaveBundle.resolve(paths));

  /// 为每个存档生成 报告.html + 报告.md + assets/，返回结果。
  static Future<List<GenerateResult>> generate(
    List<SaveBundle> bundles,
    String outRoot, {
    Set<String> skip = const {},
    String theme = 'dark',
  }) {
    final payloads = [for (final b in bundles) (b.metaPath, b.mapPath, b.statsPath, b.chroniclePath, b.previewPath, b.label)];
    return Isolate.run(() {
      final results = <GenerateResult>[];
      final usedDirs = <String>{};
      for (final p in payloads) {
        final b = SaveBundle(metaPath: p.$1, mapPath: p.$2, statsPath: p.$3, chroniclePath: p.$4, previewPath: p.$5, label: p.$6);
        final t0 = DateTime.now();
        try {
          final s = WorldSnapshot.load(b);
          // 输出目录 = "存档名·年份"，同名时加序号，保证每个存档各有一份报告
          var base = _safe('${p.$6}·${s.year}年');
          var name = base;
          for (var i = 2; !usedDirs.add(name); i++) {
            name = '${base}_$i';
          }
          final dir = Directory('$outRoot/$name')..createSync(recursive: true);
          final chapters = buildChapters(s, skip: skip);
          // 供桌面端"报告速览"用：从已生成的章节里挑三个代表性图表
          ChartLine? firstLine;
          ChartBar? firstBar;
          ChartPie? firstPie;
          for (final c in chapters) {
            for (final b in c.blocks) {
              if (b is ChartLine && firstLine == null) firstLine = b;
              if (b is ChartBar && firstBar == null) firstBar = b;
              if (b is ChartPie && firstPie == null) firstPie = b;
            }
          }
          final charts = <Block>[if (firstLine != null) firstLine, if (firstBar != null) firstBar, if (firstPie != null) firstPie];
          final report = Report(
            title: '世界报告 · ${s.year} 年',
            generatedAt: DateTime.now(),
            year: s.year,
            chapters: chapters,
            highlights: reportHighlights(s),
            snapshotLabel: '${p.$6}（${s.year} 年，人口 ${s.population}）',
          );
          File('${dir.path}/报告.html').writeAsStringSync(HtmlRender.reportHtml(report, s, theme: theme));
          final (md, _) = HtmlRender.reportMarkdown(report, s, dir);
          File('${dir.path}/报告.md').writeAsStringSync(md);
          s.close();
          results.add(GenerateResult.ok(label: '${p.$6}（${s.year} 年）', year: report.year, population: s.population, outDir: dir.path, htmlPath: '${dir.path}/报告.html', ms: DateTime.now().difference(t0).inMilliseconds, charts: charts));
        } catch (e, st) {
          results.add(GenerateResult.fail(label: p.$6, outDir: outRoot, error: '$e\n$st'));
        }
      }
      return results;
    });
  }

  static String _safe(String s) => s.replaceAll(RegExp(r'[^0-9A-Za-z一-龥._-]'), '_');
}

class GenerateResult {
  GenerateResult.ok({required this.label, required this.year, required this.population, required this.outDir, required this.htmlPath, required this.ms, this.charts = const []})
      : error = null;
  GenerateResult.fail({required this.label, required this.outDir, required this.error})
      : year = 0,
        population = 0,
        ms = 0,
        htmlPath = null,
        charts = const [];

  final String label;
  final int year;
  final int population;
  final String outDir;
  final String? htmlPath;
  final int ms;

  /// 报告里的代表性图表（桌面端速览用）。
  final List<Block> charts;
  final String? error;
  bool get ok => error == null;
}
