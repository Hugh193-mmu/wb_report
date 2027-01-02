import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:wb_analysis/wb_analysis.dart';

import 'wb_theme.dart';

/// ---------------------------------------------------------------------------
/// 应用内图表：直接消费 wb_analysis 的图表规格（ChartLine/ChartBar/ChartPie），
/// 视觉与导出报告里的 SVG 图表保持同一套规范（同一色板、同样的圆角与留白）。
/// ---------------------------------------------------------------------------

/// 图表卡片：按块类型分发。
class WbChartCard extends StatelessWidget {
  const WbChartCard({super.key, required this.block, this.height = 220});

  final Block block;
  final double height;

  @override
  Widget build(BuildContext context) {
    // 公共字段不做类型提升，先取到局部变量
    final Block b = block;
    if (b is ChartLine) return WbLineChart(chart: b, height: height);
    if (b is ChartBar) return WbBarChart(chart: b, height: height);
    if (b is ChartPie) return WbDonutChart(chart: b, height: height);
    return const SizedBox.shrink();
  }
}

/// 折线图。
class WbLineChart extends StatelessWidget {
  const WbLineChart({super.key, required this.chart, this.height = 220});

  final ChartLine chart;
  final double height;

  @override
  Widget build(BuildContext context) {
    final List<LineSeries> series =
        chart.series.where((LineSeries s) => s.points.isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (chart.title.isNotEmpty) ...<Widget>[
          Text(
            chart.title,
            style: const TextStyle(
              color: WbColors.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _LinePainter(chart, series)),
        ),
        if (series.length > 1) ...<Widget>[
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: <Widget>[
              for (var i = 0; i < series.length; i++)
                _LegendDot(
                  color: WbColors.chart[i % WbColors.chart.length],
                  label: series[i].name,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// 柱状图（纵向 / 横向都支持）。
class WbBarChart extends StatelessWidget {
  const WbBarChart({super.key, required this.chart, this.height = 220});

  final ChartBar chart;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (chart.title.isNotEmpty) ...<Widget>[
          Text(
            chart.title,
            style: const TextStyle(
              color: WbColors.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _BarPainter(chart)),
        ),
      ],
    );
  }
}

/// 环形图。
class WbDonutChart extends StatelessWidget {
  const WbDonutChart({super.key, required this.chart, this.height = 220});

  final ChartPie chart;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (chart.title.isNotEmpty) ...<Widget>[
          Text(
            chart.title,
            style: const TextStyle(
              color: WbColors.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _DonutPainter(chart)),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: <Widget>[
            for (var i = 0; i < chart.slices.length; i++)
              _LegendDot(
                color: chart.slices[i].color != null
                    ? _parseHex(chart.slices[i].color!)
                    : WbColors.chart[i % WbColors.chart.length],
                label: chart.slices[i].name,
              ),
          ],
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(color: WbColors.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}

Color _parseHex(String hex) {
  String h = hex.replaceAll('#', '');
  if (h.length == 6) h = 'FF$h';
  final int? v = int.tryParse(h, radix: 16);
  return v == null ? WbColors.brand : Color(v);
}

double _niceCeil(double v) {
  if (v <= 0) return 1;
  final double mag = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  final double n = v / mag;
  final double nice = n <= 1 ? 1 : (n <= 2 ? 2 : (n <= 5 ? 5 : 10));
  return nice * mag;
}

String _fmt(double v) {
  if (v >= 10000) return '${(v / 10000).toStringAsFixed(1)}万';
  if (v == v.roundToDouble()) return v.round().toString();
  return v.toStringAsFixed(1);
}

void _paintText(
  Canvas canvas,
  String text,
  Offset at, {
  TextAlign align = TextAlign.left,
  Color color = WbColors.textMuted,
  double size = 10,
  FontWeight weight = FontWeight.w400,
}) {
  final TextPainter tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: color, fontSize: size, height: 1.1, fontWeight: weight),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final double dx = align == TextAlign.right
      ? at.dx - tp.width
      : (align == TextAlign.center ? at.dx - tp.width / 2 : at.dx);
  tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.chart, this.series);

  final ChartLine chart;
  final List<LineSeries> series;

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) {
      _paintText(canvas, '无数据', Offset(size.width / 2, size.height / 2), align: TextAlign.center, color: WbColors.textMuted, size: 12);
      return;
    }
    const double ml = 46, mr = 16, mt = 12, mb = 26;
    final List<({double x, double y})> all = series.expand((LineSeries s) => s.points).toList();
    double xmin = all.map((({double x, double y}) p) => p.x).reduce((double a, double b) => a < b ? a : b);
    double xmax = all.map((({double x, double y}) p) => p.x).reduce((double a, double b) => a > b ? a : b);
    final double ymaxRaw = all.map((({double x, double y}) p) => p.y).reduce((double a, double b) => a > b ? a : b);
    if (xmax - xmin < 1) xmax = xmin + 1;
    final double ymax = ymaxRaw <= 0 ? 1 : _niceCeil(ymaxRaw);
    double X(double x) => ml + (x - xmin) / (xmax - xmin) * (size.width - ml - mr);
    double Y(double y) => mt + (1 - y / ymax) * (size.height - mt - mb);

    final Paint grid = Paint()
      ..color = WbColors.strokeSoft
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final double y = ymax * i / 4;
      final double yy = Y(y);
      canvas.drawLine(Offset(ml, yy), Offset(size.width - mr, yy), grid);
      _paintText(canvas, _fmt(y), Offset(ml - 8, yy), align: TextAlign.right);
    }
    for (var i = 0; i <= 4; i++) {
      final double x = xmin + (xmax - xmin) * i / 4;
      _paintText(canvas, x.round().toString(), Offset(X(x), size.height - mb + 14), align: TextAlign.center);
    }

    for (var si = 0; si < series.length; si++) {
      final LineSeries s = series[si];
      final Color color = WbColors.chart[si % WbColors.chart.length];
      final Path path = Path();
      for (var j = 0; j < s.points.length; j++) {
        final ({double x, double y}) p = s.points[j];
        final Offset pt = Offset(X(p.x), Y(p.y));
        if (j == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      if (series.length == 1 && s.points.length > 1) {
        final Path area = Path.from(path)
          ..lineTo(X(s.points.last.x), Y(0))
          ..lineTo(X(s.points.first.x), Y(0))
          ..close();
        final Rect rect = Rect.fromLTWH(0, mt, size.width, size.height - mt - mb);
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[color.al(0.30), color.al(0.0)],
            ).createShader(rect),
        );
      }
      final Paint stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (s.dash) {
        _drawDashedPath(canvas, path, stroke, 6, 5);
      } else {
        canvas.drawPath(path, stroke);
      }
      final ({double x, double y}) last = s.points.last;
      final Offset lp = Offset(X(last.x), Y(last.y));
      canvas.drawCircle(lp, 4.2, Paint()..color = color);
      canvas.drawCircle(
        lp,
        4.2,
        Paint()
          ..color = WbColors.surface
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      _paintText(
        canvas,
        _fmt(last.y),
        Offset(math.min(lp.dx + 8, size.width - mr - 40), math.max(lp.dy - 8, mt + 8)),
        color: color,
        size: 10.5,
        weight: FontWeight.w600,
      );
    }
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint, double dash, double gap) {
    for (final metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        final double end = d + dash > metric.length ? metric.length : d + dash;
        canvas.drawPath(metric.extractPath(d, end), paint);
        d = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter oldDelegate) => oldDelegate.chart != chart;
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.chart);

  final ChartBar chart;

  @override
  void paint(Canvas canvas, Size size) {
    final int n = chart.categories.length;
    if (n == 0) {
      _paintText(canvas, '无数据', Offset(size.width / 2, size.height / 2), align: TextAlign.center, color: WbColors.textMuted, size: 12);
      return;
    }
    final double maxV = chart.values.fold(0.0, (double a, double b) => a > b ? a : b);
    if (chart.horizontal) {
      const double ml = 120, mr = 46;
      final double rowH = (size.height - 6) / n;
      for (var i = 0; i < n; i++) {
        final Color color = WbColors.chart[i % WbColors.chart.length];
        final double y = 3 + i * rowH;
        final double bh = math.min(rowH - 8, 16);
        final double bw = maxV <= 0 ? 0 : chart.values[i] / maxV * (size.width - ml - mr);
        final String label = chart.categories[i].length > 12
            ? '${chart.categories[i].substring(0, 11)}…'
            : chart.categories[i];
        _paintText(canvas, label, Offset(ml - 10, y + bh / 2), align: TextAlign.right, color: WbColors.textSecondary, size: 11);
        final Rect rect = Rect.fromLTWH(ml, y, math.max(bw, 2), bh);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(8)),
          Paint()
            ..shader = LinearGradient(
              colors: <Color>[color, color.al(0.55)],
            ).createShader(rect),
        );
        final String shown = chart.valueLabel == '占比'
            ? '${(chart.values[i] * 100).round()}%'
            : _fmt(chart.values[i]);
        _paintText(canvas, shown, Offset(ml + math.max(bw, 2) + 6, y + bh / 2), color: WbColors.textSecondary, size: 10.5);
      }
      return;
    }
    const double ml = 44, mr = 8, mt = 18, mb = 28;
    final double nice = _niceCeil(maxV <= 0 ? 1 : maxV);
    final Paint grid = Paint()
      ..color = WbColors.strokeSoft
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final double y = nice * i / 4;
      final double yy = mt + (1 - y / nice) * (size.height - mt - mb);
      canvas.drawLine(Offset(ml, yy), Offset(size.width - mr, yy), grid);
      _paintText(canvas, _fmt(y), Offset(ml - 8, yy), align: TextAlign.right);
    }
    final double slot = (size.width - ml - mr) / n;
    final double bw = math.min(slot * 0.62, 42);
    for (var i = 0; i < n; i++) {
      final Color color = WbColors.chart[i % WbColors.chart.length];
      final double bh = chart.values[i] / nice * (size.height - mt - mb);
      final double x = ml + slot * i + (slot - bw) / 2;
      final double y = mt + (size.height - mt - mb) - bh;
      final Rect rect = Rect.fromLTWH(x, y, bw, math.max(bh, 2));
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[color, color.al(0.55)],
          ).createShader(rect),
      );
      _paintText(canvas, _fmt(chart.values[i]), Offset(x + bw / 2, y - 8), align: TextAlign.center, color: WbColors.textSecondary, size: 10);
      final String label = chart.categories[i].length > 6 ? '${chart.categories[i].substring(0, 5)}…' : chart.categories[i];
      _paintText(canvas, label, Offset(x + bw / 2, size.height - mb + 14), align: TextAlign.center, color: WbColors.textMuted, size: 10);
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter oldDelegate) => oldDelegate.chart != chart;
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.chart);

  final ChartPie chart;

  @override
  void paint(Canvas canvas, Size size) {
    final double total = chart.slices.fold(0.0, (double a, PieSlice s) => a + s.value);
    if (total <= 0) {
      _paintText(canvas, '无数据', Offset(size.width / 2, size.height / 2), align: TextAlign.center, color: WbColors.textMuted, size: 12);
      return;
    }
    final double stroke = math.min(size.height * 0.18, 30);
    final double r = math.min(size.height - stroke, size.width * 0.4) / 2;
    final Offset center = Offset(r + stroke / 2 + 8, size.height / 2);
    double a0 = -math.pi / 2;
    for (var i = 0; i < chart.slices.length; i++) {
      final PieSlice s = chart.slices[i];
      if (s.value <= 0) continue;
      final double sweep = s.value / total * 2 * math.pi;
      final double pad = sweep > 0.25 ? 0.05 : 0.0;
      final Color color = s.color != null
          ? _parseHex(s.color!)
          : WbColors.chart[i % WbColors.chart.length];
      final Paint p = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        a0 + pad,
        math.max(sweep - pad * 2, 0.01),
        false,
        p,
      );
      a0 += sweep;
    }
    _paintText(canvas, _fmt(total), Offset(center.dx, center.dy - 4), align: TextAlign.center, color: WbColors.textPrimary, size: 19, weight: FontWeight.w700);
    _paintText(canvas, '合计', Offset(center.dx, center.dy + 14), align: TextAlign.center, color: WbColors.textMuted, size: 10.5);
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => oldDelegate.chart != chart;
}
