import 'dart:math' as math;

import 'package:wb_analysis/wb_analysis.dart';

/// 纯 Dart 生成 SVG 图表（无 JS，手机/桌面浏览器直接可看）。
class SvgCharts {
  SvgCharts._();

  static const palette = ['#4e79a7', '#f28e2b', '#e15759', '#76b7b2', '#59a14f', '#edc948', '#b07aa1', '#ff9da7', '#9c755f', '#bab0ab', '#86bcb6', '#d37295'];

  static String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  static String _wrap(double w, double h, String inner, {String? title}) =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $w $h" width="100%" style="max-width:${w.toInt()}px;font-family:system-ui,-apple-system,\'Noto Sans CJK SC\',\'Microsoft YaHei\',sans-serif;background:#fff;border-radius:8px">'
      '${title == null ? '' : '<text x="16" y="24" font-size="15" font-weight="600" fill="#222">${esc(title)}</text>'}'
      '$inner</svg>';

  static String line(ChartLine c) {
    final w = 860.0, h = c.height;
    const ml = 48.0, mr = 16.0, mt = 58.0, mb = 36.0;
    final pts = c.series.expand((s) => s.points).toList();
    if (pts.isEmpty) return _wrap(w, h, '<text x="16" y="60" font-size="13" fill="#888">无数据</text>', title: c.title);
    var xmin = pts.map((p) => p.x).reduce((a, b) => a < b ? a : b).toDouble();
    var xmax = pts.map((p) => p.x).reduce((a, b) => a > b ? a : b).toDouble();
    final ymaxRaw = pts.map((p) => p.y).fold(0.0, (a, b) => a > b ? a : b);
    if (xmax - xmin < 1) xmax = xmin + 1;
    final ymax = _niceCeil(ymaxRaw <= 0 ? 1 : ymaxRaw);
    double X(double x) => ml + (x - xmin) / (xmax - xmin) * (w - ml - mr);
    double Y(double y) => mt + (1 - y / ymax) * (h - mt - mb);
    final sb = StringBuffer();
    // 网格
    for (var i = 0; i <= 4; i++) {
      final y = ymax * i / 4;
      sb.write('<line x1="$ml" y1="${Y(y)}" x2="${w - mr}" y2="${Y(y)}" stroke="#e5e7eb"/>');
      sb.write('<text x="${ml - 6}" y="${Y(y) + 4}" font-size="11" text-anchor="end" fill="#555">${_fmt(y)}</text>');
    }
    for (var i = 0; i <= 5; i++) {
      final x = xmin + (xmax - xmin) * i / 5;
      sb.write('<text x="${X(x)}" y="${h - mb + 16}" font-size="11" text-anchor="middle" fill="#555">${x.round()}</text>');
    }
    sb.write('<text x="${(ml + w - mr) / 2}" y="${h - 4}" font-size="11" text-anchor="middle" fill="#555">${esc(c.xLabel)}</text>');
    if (c.yLabel.isNotEmpty) sb.write('<text x="12" y="${mt + 4}" font-size="11" fill="#555">${esc(c.yLabel)}</text>');
    // 曲线
    for (var si = 0; si < c.series.length; si++) {
      final s = c.series[si];
      final col = palette[si % palette.length];
      String? d;
      var pen = false;
      for (final p in s.points) {
        final yy = Y(p.y);
        d = d == null ? 'M${X(p.x)} $yy' : '$d ${pen ? 'L' : 'M'}${X(p.x)} $yy';
        pen = true;
      }
      if (d == null) continue;
      sb.write('<path d="$d" fill="none" stroke="$col" stroke-width="2" ${s.dash ? 'stroke-dasharray="5 4"' : ''}/>');
      // 末端点+数值
      final lastP = s.points.lastWhere((p) => p.y != null, orElse: _none);
      sb.write('<circle cx="${X(lastP.x)}" cy="${Y(lastP.y)}" r="3.5" fill="$col"/>');
      sb.write('<text x="${math.min(X(lastP.x) + 6, w - mr - 40)}" y="${math.max(Y(lastP.y) - 6, mt + 10)}" font-size="11" fill="$col">${_fmt(lastP.y)}</text>');
    }
    // 图例
    var lx = ml + 8;
    for (var si = 0; si < c.series.length; si++) {
      final s = c.series[si];
      final col = palette[si % palette.length];
      sb.write('<rect x="$lx" y="${mt - 18}" width="10" height="10" fill="$col" rx="2"/>');
      sb.write('<text x="${lx + 14}" y="${mt - 9}" font-size="12" fill="#333">${esc(s.name)}</text>');
      lx += 14 + s.name.length * 13 + 18;
    }
    return _wrap(w, h, sb.toString(), title: c.title);
  }

  static String bar(ChartBar c) {
    if (c.categories.isEmpty) return _wrap(860, 120, '<text x="16" y="60" font-size="13" fill="#888">无数据</text>', title: c.title);
    final max = c.values.fold(0.0, (a, b) => a > b ? a : b);
    if (c.horizontal) {
      final rowH = 24.0;
      final w = 860.0, h = 50 + rowH * c.categories.length;
      const ml = 260.0, mr = 70.0;
      final sb = StringBuffer();
      for (var i = 0; i < c.categories.length; i++) {
        final y = 40 + i * rowH;
        final label = c.categories[i].length > 22 ? '${c.categories[i].substring(0, 21)}…' : c.categories[i];
        sb.write('<text x="${ml - 8}" y="${y + 14}" font-size="12" text-anchor="end" fill="#333">${esc(label)}</text>');
        final bw = max <= 0 ? 0.0 : c.values[i] / max * (w - ml - mr);
        sb.write('<rect x="$ml" y="$y" width="${math.max(bw, 1)}" height="16" fill="${palette[i % palette.length]}" rx="3"/>');
        sb.write('<text x="${ml + bw + 6}" y="${y + 13}" font-size="11" fill="#333">${c.valueLabel == '占比' ? '${(c.values[i] * 100).round()}%' : _fmt(c.values[i])}</text>');
      }
      return _wrap(w, h, sb.toString(), title: c.title);
    }
    final w = 860.0, h = 300.0;
    const ml = 50.0, mr = 16.0, mt = 44.0, mb = 70.0;
    final nice = _niceCeil(max <= 0 ? 1 : max);
    final sb = StringBuffer();
    for (var i = 0; i <= 4; i++) {
      final y = nice * i / 4;
      final yy = mt + (1 - y / nice) * (h - mt - mb);
      sb.write('<line x1="$ml" y1="$yy" x2="${w - mr}" y2="$yy" stroke="#e5e7eb"/><text x="${ml - 6}" y="${yy + 4}" font-size="11" text-anchor="end" fill="#555">${_fmt(y)}</text>');
    }
    final n = c.categories.length;
    final slot = (w - ml - mr) / n;
    final bw = math.min(slot * 0.7, 60.0);
    for (var i = 0; i < n; i++) {
      final bh = c.values[i] / nice * (h - mt - mb);
      final x = ml + slot * i + (slot - bw) / 2;
      sb.write('<rect x="$x" y="${mt + (h - mt - mb) - bh}" width="$bw" height="${math.max(bh, 1)}" fill="${palette[i % palette.length]}" rx="3"/>');
      final label = c.categories[i].length > 10 ? '${c.categories[i].substring(0, 9)}…' : c.categories[i];
      sb.write('<text x="${ml + slot * i + slot / 2}" y="${h - mb + 16}" font-size="11" text-anchor="end" transform="rotate(-40 ${ml + slot * i + slot / 2} ${h - mb + 16})" fill="#333">${esc(label)}</text>');
    }
    return _wrap(w, h, sb.toString(), title: c.title);
  }

  static String pie(ChartPie c) {
    final total = c.slices.fold(0.0, (a, s) => a + s.value);
    if (total <= 0) return _wrap(860, 120, '<text x="16" y="60" font-size="13" fill="#888">无数据</text>', title: c.title);
    const w = 860.0;
    final cx = 170.0, cy = 150.0, r = 110.0;
    final h = 40.0 + 24.0 * c.slices.length + 20;
    final sb = StringBuffer();
    var a0 = -math.pi / 2;
    for (var i = 0; i < c.slices.length; i++) {
      final s = c.slices[i];
      final frac = s.value / total;
      final a1 = a0 + frac * 2 * math.pi;
      final col = s.color ?? palette[i % palette.length];
      if (frac >= 0.9999) {
        sb.write('<circle cx="$cx" cy="$cy" r="$r" fill="$col"/>');
      } else {
        final x0 = cx + r * math.cos(a0), y0 = cy + r * math.sin(a0);
        final x1 = cx + r * math.cos(a1), y1 = cy + r * math.sin(a1);
        final large = frac > 0.5 ? 1 : 0;
        sb.write('<path d="M$cx $cy L${x0.toStringAsFixed(1)} ${y0.toStringAsFixed(1)} A$r $r 0 $large 1 ${x1.toStringAsFixed(1)} ${y1.toStringAsFixed(1)} Z" fill="$col" stroke="#fff" stroke-width="1"/>');
      }
      a0 = a1;
    }
    for (var i = 0; i < c.slices.length; i++) {
      final s = c.slices[i];
      final col = s.color ?? palette[i % palette.length];
      final y = 44.0 + 24.0 * i;
      sb.write('<rect x="340" y="${y - 10}" width="12" height="12" fill="$col" rx="2"/>'
          '<text x="358" y="$y" font-size="12" fill="#333">${esc(s.name)}：${_fmt(s.value)}（${(s.value / total * 100).toStringAsFixed(1)}%）</text>');
    }
    return _wrap(w, math.max(h, 300), sb.toString(), title: c.title);
  }

  static ({double x, double y}) _none() => (x: 0.0, y: 0.0);

  static double _niceCeil(double v) {
    if (v <= 0) return 1;
    final mag = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    final n = v / mag;
    final nice = n <= 1 ? 1 : n <= 2 ? 2 : n <= 5 ? 5 : 10;
    return nice * mag;
  }

  static String _fmt(double v) {
    if (v >= 10000) return '${(v / 10000).toStringAsFixed(1)}万';
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(1);
  }
}
