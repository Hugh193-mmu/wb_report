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
  }) {
    final payloads = [for (final b in bundles) (b.metaPath, b.mapPath, b.statsPath, b.chroniclePath, b.previewPath, b.label)];
    return Isolate.run(() {
      final results = <GenerateResult>[];
      for (final p in payloads) {
        final b = SaveBundle(metaPath: p.$1, mapPath: p.$2, statsPath: p.$3, chroniclePath: p.$4, previewPath: p.$5);
        final dir = Directory('$outRoot/${_safe(p.$6)}')..createSync(recursive: true);
        final t0 = DateTime.now();
        try {
          final s = WorldSnapshot.load(b);
          final chapters = buildChapters(s, skip: skip);
          final report = Report(
            title: '世界报告 · ${s.year} 年',
            generatedAt: DateTime.now(),
            year: s.year,
            chapters: chapters,
            snapshotLabel: '${p.$6}（人口 ${s.population}）',
          );
          File('${dir.path}/报告.html').writeAsStringSync(HtmlRender.reportHtml(report, s));
          final (md, _) = HtmlRender.reportMarkdown(report, s, dir);
          File('${dir.path}/报告.md').writeAsStringSync(md);
          s.close();
          results.add(GenerateResult.ok(label: p.$6, year: report.year, population: s.population, outDir: dir.path, htmlPath: '${dir.path}/报告.html', ms: DateTime.now().difference(t0).inMilliseconds));
        } catch (e, st) {
          results.add(GenerateResult.fail(label: p.$6, outDir: dir.path, error: '$e\n$st'));
        }
      }
      return results;
    });
  }

  static String _safe(String s) => s.replaceAll(RegExp(r'[^0-9A-Za-z一-龥._-]'), '_');
}

class GenerateResult {
  GenerateResult.ok({required this.label, required this.year, required this.population, required this.outDir, required this.htmlPath, required this.ms})
      : error = null;
  GenerateResult.fail({required this.label, required this.outDir, required this.error})
      : year = 0,
        population = 0,
        ms = 0,
        htmlPath = null;

  final String label;
  final int year;
  final int population;
  final String outDir;
  final String? htmlPath;
  final int ms;
  final String? error;
  bool get ok => error == null;
}
