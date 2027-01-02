import 'dart:math' as math;

import 'package:wb_analysis/wb_analysis.dart';

/// 纯 Dart 生成 SVG 图表（无 JS，手机/桌面浏览器直接可看）。
///
/// 视觉规范（v0.3 现代化改版）：
///  - 配色：现代高饱和色板，深浅主题下都可读；
///  - 折线：圆角线帽 + 末端数据点 + 单系列时带渐变面积；
///  - 柱状：圆角柱 + 顶部渐变，横向柱为胶囊形；
///  - 饼图：改为环形（甜甜圈），段间留白 + 圆角端点；
///  - 网格/文字颜色走 SVG 内置 <style>：独立 .svg 用 prefers-color-scheme，
///    放进 HTML 报告时跟随 <html data-wb-theme>（页面按钮可切换）。
class SvgCharts {
  SvgCharts._();

  static const palette = [
    '#4F8CFF', '#8B5CF6', '#F59E0B', '#10B981',
    '#EF4444', '#06B6D4', '#EC4899', '#84CC16',
    '#F97316', '#6366F1', '#14B8A6', '#A855F7',
  ];

  /// 深浅主题自适应样式（放进每个 SVG 的 <style> 内，独立 .svg 文件同样生效）。
  static const style = r'''
<style>
.wb-c-grid{stroke:#e3e9f3;stroke-width:1}
.wb-c-axis{fill:#8b9ab0;font-size:11px}
.wb-c-value{fill:#4b5a70;font-size:11px}
.wb-c-title{fill:#0f172a;font-size:15px;font-weight:600}
.wb-c-total{fill:#0f172a;font-size:22px;font-weight:700}
.wb-c-city{fill:#0f172a;stroke:rgba(255,255,255,.85);stroke-width:2.4;paint-order:stroke}
.wb-c-cityline{fill:none;stroke:#ffffff;stroke-width:3;stroke-opacity:.85}
@media (prefers-color-scheme:dark){
/* 跟随系统（独立 .svg 文件用） */
.wb-c-grid{stroke:#243043}
.wb-c-axis{fill:#66758c}
.wb-c-value{fill:#9aa8bd}
.wb-c-title{fill:#e9eef6}
.wb-c-total{fill:#e9eef6}
.wb-c-city{fill:#e9eef6;stroke:rgba(3,7,18,.85)}
.wb-c-cityline{stroke:rgba(3,7,18,.9)}
}
/* HTML 报告内由 data-wb-theme 属性显式指定，优先于系统设置 */
:root[data-wb-theme="light"] .wb-c-grid{stroke:#e3e9f3}
:root[data-wb-theme="light"] .wb-c-axis{fill:#8b9ab0}
:root[data-wb-theme="light"] .wb-c-value{fill:#4b5a70}
:root[data-wb-theme="light"] .wb-c-title{fill:#0f172a}
:root[data-wb-theme="light"] .wb-c-total{fill:#0f172a}
:root[data-wb-theme="light"] .wb-c-city{fill:#0f172a;stroke:rgba(255,255,255,.85)}
:root[data-wb-theme="light"] .wb-c-cityline{stroke:rgba(255,255,255,.85)}
:root[data-wb-theme="dark"] .wb-c-grid{stroke:#243043}
:root[data-wb-theme="dark"] .wb-c-axis{fill:#66758c}
:root[data-wb-theme="dark"] .wb-c-value{fill:#9aa8bd}
:root[data-wb-theme="dark"] .wb-c-title{fill:#e9eef6}
:root[data-wb-theme="dark"] .wb-c-total{fill:#e9eef6}
:root[data-wb-theme="dark"] .wb-c-city{fill:#e9eef6;stroke:rgba(3,7,18,.85)}
:root[data-wb-theme="dark"] .wb-c-cityline{stroke:rgba(3,7,18,.9)}
</style>''';

  static String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  static String _wrap(double w, double h, String inner, {String? title}) {
    final t = title == null ? '' : '<text class="wb-c-title" x="16" y="24">${esc(title)}</text>';
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $w $h" width="100%" '
        'style="max-width:${w.toInt()}px;font-family:system-ui,-apple-system,\'Noto Sans CJK SC\',\'Microsoft YaHei\',sans-serif">'
        '$style$t$inner</svg>';
  }

  /// 生成一个稳定的渐变 id（同一份 HTML 里多个图表不能撞 id）。
  static String _gid(String seed, int i) => 'wbg${seed.hashCode.toUnsigned(32).toRadixString(16)}_$i';

  static String _grad(String id, String color, {bool horizontal = false}) {
    final x2 = horizontal ? '1' : '0';
    final y2 = horizontal ? '0' : '1';
    return '<linearGradient id="$id" x1="0" y1="0" x2="$x2" y2="$y2">'
        '<stop offset="0" stop-color="$color"/>'
        '<stop offset="1" stop-color="$color" stop-opacity=".55"/>'
        '</linearGradient>';
  }

  static String line(ChartLine c) {
    final w = 860.0, h = c.height;
    const ml = 48.0, mr = 16.0, mt = 58.0, mb = 36.0;
    final pts = c.series.expand((s) => s.points).toList();
    if (pts.isEmpty) {
      return _wrap(w, h, '<text class="wb-c-axis" x="16" y="60">无数据</text>', title: c.title);
    }
    var xmin = pts.map((p) => p.x).reduce((a, b) => a < b ? a : b).toDouble();
    var xmax = pts.map((p) => p.x).reduce((a, b) => a > b ? a : b).toDouble();
    final ymaxRaw = pts.map((p) => p.y).fold(0.0, (a, b) => a > b ? a : b);
    if (xmax - xmin < 1) xmax = xmin + 1;
    final ymax = _niceCeil(ymaxRaw <= 0 ? 1 : ymaxRaw);
    double X(double x) => ml + (x - xmin) / (xmax - xmin) * (w - ml - mr);
    double Y(double y) => mt + (1 - y / ymax) * (h - mt - mb);
    final sb = StringBuffer();

    // 网格 + Y 轴刻度
    for (var i = 0; i <= 4; i++) {
      final y = ymax * i / 4;
      sb.write('<line class="wb-c-grid" x1="$ml" y1="${Y(y).toStringAsFixed(1)}" x2="${w - mr}" y2="${Y(y).toStringAsFixed(1)}"/>');
      sb.write('<text class="wb-c-axis" x="${ml - 8}" y="${(Y(y) + 4).toStringAsFixed(1)}" text-anchor="end">${_fmt(y)}</text>');
    }
    // X 轴刻度
    for (var i = 0; i <= 5; i++) {
      final x = xmin + (xmax - xmin) * i / 5;
      sb.write('<text class="wb-c-axis" x="${X(x).toStringAsFixed(1)}" y="${h - mb + 18}" text-anchor="middle">${x.round()}</text>');
    }
    sb.write('<text class="wb-c-axis" x="${((ml + w - mr) / 2).toStringAsFixed(1)}" y="${h - 4}" text-anchor="middle">${esc(c.xLabel)}</text>');
    if (c.yLabel.isNotEmpty) {
      sb.write('<text class="wb-c-axis" x="4" y="${mt + 4}">${esc(c.yLabel)}</text>');
    }

    // 图例（圆角胶囊）
    var lx = ml;
    for (var si = 0; si < c.series.length; si++) {
      final s = c.series[si];
      final col = palette[si % palette.length];
      sb.write('<rect x="$lx" y="${mt - 20}" width="10" height="10" rx="3" fill="$col"/>');
      sb.write('<text class="wb-c-value" x="${lx + 15}" y="${mt - 10}">${esc(s.name)}</text>');
      lx += 15 + s.name.length * 12 + 20;
    }

    // 曲线（单系列时补一层渐变面积）
    for (var si = 0; si < c.series.length; si++) {
      final s = c.series[si];
      final col = palette[si % palette.length];
      if (s.points.isEmpty) continue;
      final d = StringBuffer();
      for (var i = 0; i < s.points.length; i++) {
        final p = s.points[i];
        d.write('${i == 0 ? 'M' : 'L'}${X(p.x).toStringAsFixed(1)} ${Y(p.y).toStringAsFixed(1)} ');
      }
      if (c.series.length == 1 && s.points.length > 1) {
        final gid = _gid(c.title, si);
        sb.write('<defs>${_grad(gid, col)}</defs>');
        final first = s.points.first;
        final last = s.points.last;
        sb.write('<path d="${d.toString()}L${X(last.x).toStringAsFixed(1)} ${Y(0).toStringAsFixed(1)} L${X(first.x).toStringAsFixed(1)} ${Y(0).toStringAsFixed(1)} Z" fill="url(#$gid)" stroke="none"/>');
      }
      sb.write('<path d="${d.toString()}" fill="none" stroke="$col" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"'
          '${s.dash ? ' stroke-dasharray="6 5"' : ''}/>');
      // 末端数据点 + 数值
      final lastP = s.points.last;
      sb.write('<circle cx="${X(lastP.x).toStringAsFixed(1)}" cy="${Y(lastP.y).toStringAsFixed(1)}" r="4.2" fill="$col" stroke="#fff" stroke-width="2"/>');
      sb.write('<text class="wb-c-value" x="${math.min(X(lastP.x) + 8, w - mr - 44).toStringAsFixed(1)}" y="${math.max(Y(lastP.y) - 7, mt + 10).toStringAsFixed(1)}">${_fmt(lastP.y)}</text>');
    }
    return _wrap(w, h, sb.toString(), title: c.title);
  }

  static String bar(ChartBar c) {
    if (c.categories.isEmpty) {
      return _wrap(860, 120, '<text class="wb-c-axis" x="16" y="60">无数据</text>', title: c.title);
    }
    final max = c.values.fold(0.0, (a, b) => a > b ? a : b);
    if (c.horizontal) {
      final rowH = 30.0;
      final w = 860.0, h = 52 + rowH * c.categories.length;
      const ml = 250.0, mr = 78.0;
      final sb = StringBuffer();
      for (var i = 0; i < c.categories.length; i++) {
        final y = 40 + i * rowH;
        final label = c.categories[i].length > 20 ? '${c.categories[i].substring(0, 19)}…' : c.categories[i];
        sb.write('<text class="wb-c-value" x="${ml - 12}" y="${y + 13}" text-anchor="end">${esc(label)}</text>');
        final bw = max <= 0 ? 0.0 : c.values[i] / max * (w - ml - mr);
        final col = palette[i % palette.length];
        final gid = _gid(c.title, i);
        sb.write('<defs>${_grad(gid, col, horizontal: true)}</defs>');
        sb.write('<rect x="$ml" y="$y" width="${math.max(bw, 2).toStringAsFixed(1)}" height="17" rx="8.5" fill="url(#$gid)"/>');
        final shown = c.valueLabel == '占比' ? '${(c.values[i] * 100).round()}%' : _fmt(c.values[i]);
        sb.write('<text class="wb-c-value" x="${(ml + bw + 8).toStringAsFixed(1)}" y="${y + 13}">${shown}</text>');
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
      sb.write('<line class="wb-c-grid" x1="$ml" y1="${yy.toStringAsFixed(1)}" x2="${w - mr}" y2="${yy.toStringAsFixed(1)}"/>');
      sb.write('<text class="wb-c-axis" x="${ml - 8}" y="${(yy + 4).toStringAsFixed(1)}" text-anchor="end">${_fmt(y)}</text>');
    }
    final n = c.categories.length;
    final slot = (w - ml - mr) / n;
    final bw = math.min(slot * 0.62, 52.0);
    for (var i = 0; i < n; i++) {
      final bh = c.values[i] / nice * (h - mt - mb);
      final x = ml + slot * i + (slot - bw) / 2;
      final col = palette[i % palette.length];
      final gid = _gid(c.title, i);
      sb.write('<defs>${_grad(gid, col)}</defs>');
      sb.write('<rect x="${x.toStringAsFixed(1)}" y="${(mt + (h - mt - mb) - bh).toStringAsFixed(1)}" width="${bw.toStringAsFixed(1)}" height="${math.max(bh, 2).toStringAsFixed(1)}" rx="7" fill="url(#$gid)"/>');
      final label = c.categories[i].length > 10 ? '${c.categories[i].substring(0, 9)}…' : c.categories[i];
      final lx = ml + slot * i + slot / 2;
      sb.write('<text class="wb-c-axis" x="${lx.toStringAsFixed(1)}" y="${h - mb + 16}" text-anchor="end" transform="rotate(-40 ${lx.toStringAsFixed(1)} ${h - mb + 16})">${esc(label)}</text>');
    }
    return _wrap(w, h, sb.toString(), title: c.title);
  }

  /// 饼图（环形）：段间留白 + 圆角端点 + 中心总量。
  static String pie(ChartPie c) {
    final total = c.slices.fold(0.0, (a, s) => a + s.value);
    if (total <= 0) {
      return _wrap(860, 120, '<text class="wb-c-axis" x="16" y="60">无数据</text>', title: c.title);
    }
    const w = 860.0;
    final cx = 190.0, cy = 172.0, r = 104.0, sw = 30.0;
    // 图例单行一项；超过 14 项时两列排布，避免图过高
    final cols = c.slices.length > 14 ? 2 : 1;
    final rows = (c.slices.length / cols).ceil();
    final h = math.max(340.0, 56 + 30.0 * rows);
    final sb = StringBuffer();
    var a0 = -math.pi / 2;
    for (var i = 0; i < c.slices.length; i++) {
      final s = c.slices[i];
      final frac = s.value / total;
      if (frac <= 0) continue;
      final sweep = frac * 2 * math.pi;
      final pad = sweep > 0.12 ? 0.035 : 0.0;
      final start = a0 + pad;
      final end = a0 + sweep - pad;
      final col = s.color ?? palette[i % palette.length];
      if (sweep >= 6.28 - 0.001) {
        sb.write('<circle cx="$cx" cy="$cy" r="$r" fill="none" stroke="$col" stroke-width="$sw"/>');
      } else {
        final x0 = cx + r * math.cos(start), y0 = cy + r * math.sin(start);
        final x1 = cx + r * math.cos(end), y1 = cy + r * math.sin(end);
        final large = (end - start) > math.pi ? 1 : 0;
        sb.write('<path d="M${x0.toStringAsFixed(1)} ${y0.toStringAsFixed(1)} A$r $r 0 $large 1 ${x1.toStringAsFixed(1)} ${y1.toStringAsFixed(1)}" fill="none" stroke="$col" stroke-width="$sw" stroke-linecap="round"/>');
      }
      a0 += sweep;
    }
    // 中心文字
    sb.write('<text class="wb-c-total" x="$cx" y="${cy - 2}" text-anchor="middle">${_fmt(total)}</text>');
    sb.write('<text class="wb-c-axis" x="$cx" y="${cy + 18}" text-anchor="middle">合计</text>');
    // 图例
    for (var i = 0; i < c.slices.length; i++) {
      final s = c.slices[i];
      final col = s.color ?? palette[i % palette.length];
      final colIdx = i ~/ rows;
      final lx = 400.0 + colIdx * (440.0 / cols);
      final y = 60 + 30.0 * (i % rows);
      var name = s.name;
      if (name.length > 22) name = '${name.substring(0, 21)}…';
      sb.write('<rect x="${lx.toStringAsFixed(1)}" y="${(y - 10).toStringAsFixed(1)}" width="12" height="12" rx="4" fill="$col"/>');
      sb.write('<text x="${(lx + 20).toStringAsFixed(1)}" y="${y.toStringAsFixed(1)}"><tspan class="wb-c-value">${esc(name)}</tspan><tspan class="wb-c-axis" dx="8">${_fmt(s.value)} · ${(s.value / total * 100).toStringAsFixed(1)}%</tspan></text>');
    }
    return _wrap(w, h, sb.toString(), title: c.title);
  }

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
