import 'dart:io';

import 'package:wb_analysis/wb_analysis.dart';
import 'package:wb_model/wb_model.dart';

import 'report_theme.dart';
import 'svg_charts.dart';

/// HTML（自包含，内联 SVG）与 Markdown（图表落为 .svg 文件）渲染。
///
/// 视觉改版（v0.3）：页头改为渐变 Hero + 指标卡，章节卡片化，导航胶囊化，
/// 表格/提示框/图表统一为现代圆角卡片风格；样式集中放在 report_theme.dart。
class HtmlRender {
  HtmlRender._();

  static const regionPalette = ['#dbe9f5', '#8dd3c7', '#ffffb3', '#bebada', '#fb8072', '#80b1d3', '#fdb462', '#b3de69', '#fccde5', '#bc80bd', '#ffed6f', '#a6cee3', '#fb9a99', '#cab2d6', '#b2df8a', '#1f78b4', '#33a02c', '#e31a1c', '#ff7f00', '#6a3d9a', '#b15928', '#fbb4ae', '#b3cde3', '#ccebc5', '#decbe4', '#fed9a6', '#e5d8bd', '#f2f2f2', '#c7e9c0', '#40b3d2'];

  /// 去掉章节标题里的"一、"前缀，编号交给角标显示。
  static String _chapterTitle(String title) {
    final m = RegExp(r'^\s*[一二三四五六七八九十]+、\s*').firstMatch(title);
    return m == null ? title : title.substring(m.end);
  }

  static String _index(int i) => (i + 1).toString().padLeft(2, '0');

  /// 地图 SVG（游戏视角：y 小 = 南，在底部）。
  static String mapSvg(WorldSnapshot s, String kind) {
    final w = s.regions.map?.width ?? 120;
    final h = s.regions.map?.height ?? 104;
    const cell = 8.0;
    final W = w * cell, H = h * cell;
    final colors = List<String>.generate(w * h, (_) => '#eef3f8');
    if (kind == 'regions' && s.regions.map != null) {
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final v = s.regions.map!.atTile(x, y);
          colors[y * w + x] = v <= 0 || v >= regionPalette.length ? '#eef3f8' : (v == 1 ? '#dbe9f5' : regionPalette[v]);
        }
      }
    } else if (kind == 'kingdoms') {
      // 每格按最近城市所属国家着色（仅示意势力范围）
      final cities = <({double x, double y, int k})>[];
      for (final c in s.cities) {
        final p = s.cityPos(c);
        if (p != null && c['kingdomID'] is int) cities.add((x: p.x, y: p.y, k: c['kingdomID'] as int));
      }
      final kids = cities.map((e) => e.k).toSet().toList();
      String col(int k) => SvgCharts.palette[kids.indexOf(k) % SvgCharts.palette.length];
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          if (s.regions.map != null && s.regions.map!.atTile(x, y) == 1) {
            colors[y * w + x] = '#dbe9f5';
            continue;
          }
          var best = -1, bd = 1e9;
          for (final c in cities) {
            final d = (c.x - x) * (c.x - x) + (c.y - y) * (c.y - y);
            if (d < bd) {
              bd = d;
              best = c.k;
            }
          }
          if (best >= 0) colors[y * w + x] = col(best);
        }
      }
    }
    final sb = StringBuffer();
    for (var y = h - 1; y >= 0; y--) {
      var x = 0;
      while (x < w) {
        final c = colors[y * w + x];
        var x2 = x;
        while (x2 + 1 < w && colors[y * w + x2 + 1] == c) {
          x2++;
        }
        sb.write('<rect x="${x * cell}" y="${(h - 1 - y) * cell}" width="${(x2 - x + 1) * cell}" height="$cell" fill="$c"/>');
        x = x2 + 1;
      }
    }
    // 城市
    final maxPop = s.cityPopulation.values.fold(0, (a, b) => a > b ? a : b);
    for (final c in s.cities) {
      final p = s.cityPos(c);
      if (p == null) continue;
      final pop = s.cityPop(c['id'] as int);
      final r = 2.5 + 5 * (maxPop == 0 ? 0 : pop / maxPop);
      final yy = (h - p.y) * cell;
      final xx = p.x * cell;
      final isCap = s.kingdoms.any((k) => k['capitalID'] == c['id']);
      sb.write('<circle cx="${xx.toStringAsFixed(1)}" cy="${yy.toStringAsFixed(1)}" r="${r.toStringAsFixed(1)}" fill="#0f172a" fill-opacity="0.85" stroke="#ffffff" stroke-width="${isCap ? 2 : 1}"/>');
      if (pop >= 30 || isCap) {
        sb.write('<text class="wb-c-city" x="${(xx + r + 2).toStringAsFixed(1)}" y="${(yy + 4).toStringAsFixed(1)}">${SvgCharts.esc(c['name'] as String)}</text>');
      }
    }
    // 辖区编号
    if (kind == 'regions' && s.regions.map != null) {
      final byReg = s.citiesByRegionOrdinal();
      for (final r in s.regions.records) {
        if (r.isSea) continue;
        final c = s.regions.map!.centroid(r.ordinal);
        if (c == null) continue;
        final n = (byReg[r.ordinal] ?? []).length;
        sb.write('<text class="wb-c-city" x="${(c.x * cell).toStringAsFixed(1)}" y="${((h - c.y) * cell + 4).toStringAsFixed(1)}" text-anchor="middle">${r.ordinal}${n > 0 ? '·$n城' : ''}</text>');
      }
    }
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $W $H" width="100%" style="max-width:100%;font-family:system-ui,-apple-system,\'Noto Sans CJK SC\',\'Microsoft YaHei\',sans-serif">'
        '${SvgCharts.style}'
        '<text class="wb-c-axis" x="8" y="${H - 6}">西南</text><text class="wb-c-axis" x="${W - 8}" y="${H - 6}" text-anchor="end">东南</text>'
        '<text class="wb-c-axis" x="8" y="16">西北</text><text class="wb-c-axis" x="${W - 8}" y="16" text-anchor="end">东北</text>'
        '${sb.toString()}</svg>';
  }

  static String chart(Block b, WorldSnapshot s) {
    if (b is ChartLine) return SvgCharts.line(b);
    if (b is ChartBar) return SvgCharts.bar(b);
    if (b is ChartPie) return SvgCharts.pie(b);
    if (b is MapBlock) return mapSvg(s, b.kind);
    return '';
  }

  static String _inline(String text) => SvgCharts.esc(text).replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => '<b>${m[1]}</b>').replaceAll('\n', '<br>');

  /// 生成自包含 HTML 报告。[theme] 为默认主题：dark（默认）/ light / auto（跟随系统），
  /// 页面右下角有浮动按钮可随时切换并记忆。
  static String reportHtml(Report r, WorldSnapshot s, {String theme = 'dark'}) {
    final sb = StringBuffer();
    sb.write('${reportHtmlOpen('zh-CN', theme)}<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
        '<title>${SvgCharts.esc(r.title)}</title><style>${reportThemeCss}</style></head><body><div class="wrap">');

    // Hero
    sb.write('<header class="hero">'
        '<span class="hero-badge">WorldBox 存档报告</span>'
        '<h1>${SvgCharts.esc(r.title)}</h1>'
        '<div class="hero-meta">'
        '<span>存档：${SvgCharts.esc(r.snapshotLabel)}</span>'
        '<span>生成于 ${r.generatedAt.toIso8601String().substring(0, 16).replaceAll('T', ' ')}</span>'
        '<span>wb_report v${Fmt.version}（非官方工具）</span>'
        '</div>');
    if (r.highlights.isNotEmpty) {
      sb.write('<div class="kpis">');
      for (final h in r.highlights) {
        sb.write('<div class="kpi"><div class="kpi-label">${SvgCharts.esc(h.label)}</div><div class="kpi-value">${SvgCharts.esc(h.value)}</div></div>');
      }
      sb.write('</div>');
    }
    sb.write('</header>');

    // 章节导航
    sb.write('<nav>');
    for (var i = 0; i < r.chapters.length; i++) {
      final c = r.chapters[i];
      sb.write('<a href="#${c.id}"><span class="nav-index">${_index(i)}</span>${SvgCharts.esc(_chapterTitle(c.title))}</a>');
    }
    sb.write('</nav>');

    // 章节
    for (var i = 0; i < r.chapters.length; i++) {
      final c = r.chapters[i];
      sb.write('<section id="${c.id}"><h2><span class="sec-index">${_index(i)}</span>${SvgCharts.esc(_chapterTitle(c.title))}</h2>');
      for (final b in c.blocks) {
        if (b is Heading) {
          sb.write('<h3>${SvgCharts.esc(b.text)}</h3>');
        } else if (b is Paragraph) {
          sb.write('<p>${_inline(b.text)}</p>');
        } else if (b is Callout) {
          sb.write('<div class="callout ${b.kind}">${_inline(b.text)}</div>');
        } else if (b is TableBlock) {
          sb.write('<div class="tablewrap"><table><thead><tr>${b.headers.map((h) => '<th>${SvgCharts.esc(h)}</th>').join()}</tr></thead><tbody>');
          for (final row in b.rows) {
            sb.write('<tr>${row.map((v) => '<td>${v == null || v == '' ? '—' : SvgCharts.esc('$v')}</td>').join()}</tr>');
          }
          sb.write('</tbody></table></div>');
          if (b.note != null) sb.write('<div class="note">${SvgCharts.esc(b.note!)}</div>');
        } else if (b is ChartLine || b is ChartBar || b is ChartPie || b is MapBlock) {
          sb.write('<div class="chart">${chart(b, s)}</div>');
          if (b is MapBlock && b.note != null) sb.write('<div class="note">${SvgCharts.esc(b.note!)}</div>');
        }
      }
      sb.write('</section>');
    }
    sb.write('<footer>由 wb_report 生成 · 数据来自本地 WorldBox 存档与模组 custom_data · 内容含"推测/未知"标注，以附录口径说明为准</footer>');
    sb.write(reportThemeToggle);
    sb.write('</body></html>');
    return sb.toString();
  }

  /// Markdown + assets/<n>.svg。返回 (md, 写出的文件路径列表)。
  static (String, List<String>) reportMarkdown(Report r, WorldSnapshot s, Directory outDir) {
    final assets = Directory('${outDir.path}/assets')..createSync(recursive: true);
    final sb = StringBuffer();
    var n = 0;
    sb.writeln('# ${r.title}\n');
    sb.writeln('> 存档：${r.snapshotLabel} · 年份 ${r.year} · 生成于 ${r.generatedAt.toIso8601String().substring(0, 16).replaceAll('T', ' ')} · wb_report v${Fmt.version}（非官方工具）\n');
    if (r.highlights.isNotEmpty) {
      sb.writeln('| 指标 | 数值 |');
      sb.writeln('|---|---|');
      for (final h in r.highlights) {
        sb.writeln('| ${h.label} | ${h.value} |');
      }
      sb.writeln();
    }
    for (final c in r.chapters) {
      sb.writeln('\n## ${c.title}\n');
      for (final b in c.blocks) {
        if (b is Heading) {
          sb.writeln('\n### ${b.text}\n');
        } else if (b is Paragraph) {
          sb.writeln('${b.text}\n');
        } else if (b is Callout) {
          sb.writeln('> ${b.text.replaceAll('\n', '\n> ')}\n');
        } else if (b is TableBlock) {
          sb.writeln('| ${b.headers.join(' | ')} |');
          sb.writeln('|${b.headers.map((_) => '---').join('|')}|');
          for (final row in b.rows) {
            sb.writeln('| ${row.map((v) => (v == null || v == '') ? '—' : '$v'.replaceAll('|', '／')).join(' | ')} |');
          }
          if (b.note != null) sb.writeln('\n>${b.note}\n');
          sb.writeln();
        } else if (b is ChartLine || b is ChartBar || b is ChartPie || b is MapBlock) {
          n++;
          final name = '${n.toString().padLeft(2, '0')}_${c.id}.svg';
          File('${assets.path}/$name').writeAsStringSync(chart(b, s));
          final title = switch (b) { ChartLine e => e.title, ChartBar e => e.title, ChartPie e => e.title, MapBlock e => e.title, _ => '' };
          sb.writeln('![${title.replaceAll('[', '(').replaceAll(']', ')')}](assets/$name)\n');
          if (b is MapBlock && b.note != null) sb.writeln('> ${b.note}\n');
        }
      }
    }
    return (sb.toString(), [assets.path]);
  }
}
