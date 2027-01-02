import 'package:wb_model/wb_model.dart';

/// 报告 = 若干章节；章节 = 若干块。块是"渲染无关"的，由 wb_render 决定输出 HTML/MD。
abstract class Block {
  const Block();
}

class Heading extends Block {
  const Heading(this.text);
  final String text;
}

class Paragraph extends Block {
  const Paragraph(this.text);
  final String text;
}

/// 提示框（口径说明/推测标注）。
class Callout extends Block {
  const Callout(this.text, {this.kind = 'info'});
  final String text;
  final String kind; // info | warn | note
}

class TableBlock extends Block {
  const TableBlock(this.headers, this.rows, {this.note});
  final List<String> headers;
  final List<List<Object?>> rows;
  final String? note;
}

class LineSeries {
  const LineSeries(this.name, this.points, {this.dash = false});
  final String name;
  final List<({double x, double y})> points;
  final bool dash;
}

class ChartLine extends Block {
  const ChartLine(this.title, this.series, {this.xLabel = '年', this.yLabel = '', this.height = 260});
  final String title;
  final List<LineSeries> series;
  final String xLabel;
  final String yLabel;
  final double height;
}

class ChartBar extends Block {
  const ChartBar(this.title, this.categories, this.values, {this.horizontal = false, this.valueLabel = ''});
  final String title;
  final List<String> categories;
  final List<double> values;
  final bool horizontal;
  final String valueLabel;
}

class ChartPie extends Block {
  const ChartPie(this.title, this.slices);
  final String title;
  final List<PieSlice> slices;
}

class PieSlice {
  const PieSlice(this.name, this.value, {this.color});
  final String name;
  final double value;
  final String? color;
}

/// 地图块：kind = regions | kingdoms | culture
class MapBlock extends Block {
  const MapBlock(this.title, {required this.kind, required this.width, required this.height, this.note});
  final String title;
  final String kind;
  final int width; // 格
  final int height;
  final String? note;
}

class Chapter {
  const Chapter(this.title, this.blocks, {this.anchor});
  final String title;
  final List<Block> blocks;
  final String? anchor;
  String get id => anchor ?? title;
}

class Report {
  const Report({required this.title, required this.generatedAt, required this.year, required this.chapters, required this.snapshotLabel, this.highlights = const []});
  final String title;
  final DateTime generatedAt;
  final int year;
  final List<Chapter> chapters;
  final String snapshotLabel;

  /// 页头指标卡（如"国家 7 / 人口 1234 / 战争 9"）。渲染层自行决定怎么展示。
  final List<({String label, String value})> highlights;
}

/// 小工具
class Fmt {
  Fmt._();

  static String n(num? v) {
    if (v == null) return '—';
    if (v is double && v == v.roundToDouble()) return v.toInt().toString();
    return v is double ? v.toStringAsFixed(1) : v.toString();
  }

  static String pct(double? v) => v == null ? '—' : '${(v * 100).toStringAsFixed(0)}%';

  static String years(num? t0, num? t1) {
    if (t0 == null) return '—';
    final a = ModYears(t0);
    final b = t1 == null ? null : ModYears(t1);
    return b == null ? '$a–' : '$a–$b';
  }

  static int ModYears(num ticks) => (ticks / 60).round();

  /// 工具版本号（报告页眉/页脚用）。
  static const String version = '0.3.5.2';

  /// 事件时间：60 ticks = 1 年，按每月 5 ticks 折算"年·月"（近似，1 tick ≈ 6 天）。
  static String date(num ticks) {
    final y = (ticks / 60).floor();
    final m = ((ticks % 60) / 5).floor() + 1;
    return '${y}年${m}月';
  }
}

/// 年度序列里取非空列的点。
List<({double x, double y})> points(List<Map<String, Object?>> rows, String col) {
  final out = <({double x, double y})>[];
  for (final r in rows) {
    final v = r[col];
    final y = r['year'];
    if (v is num && y is num) out.add((x: y.toDouble(), y: v.toDouble()));
  }
  return out;
}

/// 国家年度序列（合并 1/5/10/50/100 年采样表，覆盖全历史）。
List<Map<String, Object?>> kingdomYearly(WorldSnapshot s, int id, [List<String>? cols]) => s.stats.mergedSeries('Kingdom', id: id, columns: cols);

List<Map<String, Object?>> cityYearly(WorldSnapshot s, int id, [List<String>? cols]) => s.stats.mergedSeries('City', id: id, columns: cols);

/// 世界年度序列（合并全部采样表，从开图年份到存档年份）。
List<Map<String, Object?>> worldYearly(WorldSnapshot s, [List<String>? cols]) => s.stats.mergedSeries('World', columns: cols);
