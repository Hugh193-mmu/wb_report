import 'dart:io';

import 'package:wb_analysis/wb_analysis.dart';
import 'package:wb_model/wb_model.dart';

import 'svg_charts.dart';

/// HTML（自包含，内联 SVG）与 Markdown（图表落为 .svg 文件）渲染。
class HtmlRender {
  HtmlRender._();

  static const regionPalette = ['#dbe9f5', '#8dd3c7', '#ffffb3', '#bebada', '#fb8072', '#80b1d3', '#fdb462', '#b3de69', '#fccde5', '#bc80bd', '#ffed6f', '#a6cee3', '#fb9a99', '#cab2d6', '#b2df8a', '#1f78b4', '#33a02c', '#e31a1c', '#ff7f00', '#6a3d9a', '#b15928', '#fbb4ae', '#b3cde3', '#ccebc5', '#decbe4', '#fed9a6', '#e5d8bd', '#f2f2f2', '#c7e9c0', '#40b3d2'];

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
      sb.write('<circle cx="${xx.toStringAsFixed(1)}" cy="${yy.toStringAsFixed(1)}" r="${r.toStringAsFixed(1)}" fill="#222" fill-opacity="0.85" stroke="#fff" stroke-width="${isCap ? 2 : 1}"/>');
      if (pop >= 30 || isCap) {
        sb.write('<text x="${(xx + r + 2).toStringAsFixed(1)}" y="${(yy + 4).toStringAsFixed(1)}" font-size="11" fill="#111" paint-order="stroke" stroke="#fff" stroke-width="2.5" stroke-opacity="0.8">${SvgCharts.esc(c['name'] as String)}</text>');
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
        sb.write('<text x="${(c.x * cell).toStringAsFixed(1)}" y="${((h - c.y) * cell + 4).toStringAsFixed(1)}" font-size="11" font-weight="700" text-anchor="middle" fill="#1f2937" paint-order="stroke" stroke="#fff" stroke-width="3" stroke-opacity="0.9">${r.ordinal}${n > 0 ? '·$n城' : ''}</text>');
      }
    }
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $W $H" width="100%" style="max-width:100%;background:#fff;border-radius:8px;font-family:system-ui,-apple-system,\'Noto Sans CJK SC\',\'Microsoft YaHei\',sans-serif">'
        '<text x="8" y="${H - 6}" font-size="12" fill="#555">西南</text><text x="${W - 8}" y="${H - 6}" font-size="12" text-anchor="end" fill="#555">东南</text>'
        '<text x="8" y="16" font-size="12" fill="#555">西北</text><text x="${W - 8}" y="16" font-size="12" text-anchor="end" fill="#555">东北</text>'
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

  static String reportHtml(Report r, WorldSnapshot s) {
    final sb = StringBuffer();
    sb.write('<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
        '<title>${SvgCharts.esc(r.title)}</title><style>'
        'body{font-family:system-ui,-apple-system,"Noto Sans CJK SC","Microsoft YaHei",sans-serif;color:#1f2937;margin:0;background:#f6f7f9;line-height:1.6}'
        '.wrap{max-width:960px;margin:0 auto;padding:16px}'
        'header{background:#1f4e79;color:#fff;padding:28px 20px;border-radius:12px}'
        'header h1{margin:0 0 8px;font-size:24px}header .meta{font-size:13px;opacity:.9}'
        'nav{position:sticky;top:0;background:#fff;border-bottom:1px solid #e5e7eb;z-index:5;padding:8px 16px;display:flex;flex-wrap:wrap;gap:8px;border-radius:0 0 8px 8px}'
        'nav a{font-size:13px;color:#1f4e79;text-decoration:none;padding:4px 10px;border-radius:999px;background:#eef3f8}'
        'section{background:#fff;border-radius:12px;padding:16px 18px;margin:16px 0;box-shadow:0 1px 2px rgba(0,0,0,.04)}'
        'h2{font-size:20px;margin:0 0 12px;border-left:4px solid #1f4e79;padding-left:10px}h3{font-size:16px;margin:18px 0 8px}'
        'table{border-collapse:collapse;width:100%;font-size:13px;display:block;overflow-x:auto;white-space:nowrap}'
        'th,td{border:1px solid #e5e7eb;padding:5px 8px;text-align:left}th{background:#f3f4f6;position:sticky;top:0}tr:nth-child(even) td{background:#fafafa}'
        '.note{font-size:12px;color:#6b7280;margin:6px 0 12px}.callout{border-left:4px solid #60a5fa;background:#eff6ff;padding:10px 12px;border-radius:6px;font-size:13px;margin:10px 0}'
        '.callout.warn{border-color:#f59e0b;background:#fffbeb}.callout.note{border-color:#9ca3af;background:#f9fafb}'
        'p{font-size:14px}.chart{margin:8px 0 16px}.chart svg{width:100%;height:auto}'
        '@media(max-width:600px){.wrap{padding:8px}section{padding:12px}h2{font-size:17px}}'
        '</style></head><body><div class="wrap">');
    sb.write('<header><h1>${SvgCharts.esc(r.title)}</h1><div class="meta">存档：${SvgCharts.esc(r.snapshotLabel)} · 年份 ${r.year} · 生成于 ${r.generatedAt.toIso8601String().substring(0, 16).replaceAll('T', ' ')} · wb_report v${Fmt.version}（非官方工具）</div></header>');
    sb.write('<nav>${r.chapters.map((c) => '<a href="#${c.id}">${SvgCharts.esc(c.title)}</a>').join('')}</nav>');
    for (final c in r.chapters) {
      sb.write('<section id="${c.id}"><h2>${SvgCharts.esc(c.title)}</h2>');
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
    sb.write('<footer style="font-size:12px;color:#6b7280;text-align:center;padding:12px">由 wb_report 生成 · 数据来自本地 WorldBox 存档与模组 custom_data</footer></div></body></html>');
    return sb.toString();
  }

  /// Markdown + assets/<n>.svg。返回 (md, 写出的文件路径列表)。
  static (String, List<String>) reportMarkdown(Report r, WorldSnapshot s, Directory outDir) {
    final assets = Directory('${outDir.path}/assets')..createSync(recursive: true);
    final sb = StringBuffer();
    var n = 0;
    sb.writeln('# ${r.title}\n');
    sb.writeln('> 存档：${r.snapshotLabel} · 年份 ${r.year} · 生成于 ${r.generatedAt.toIso8601String().substring(0, 16).replaceAll('T', ' ')} · wb_report v${Fmt.version}（非官方工具）\n');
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
          if (b.note != null) sb.writeln('\n*$b.note*');
          sb.writeln();
        } else if (b is ChartLine || b is ChartBar || b is ChartPie || b is MapBlock) {
          n++;
          final name = '${n.toString().padLeft(2, '0')}_${c.id}.svg';
          File('${assets.path}/$name').writeAsStringSync(chart(b, s));
          final title = switch (b) { ChartLine e => e.title, ChartBar e => e.title, ChartPie e => e.title, MapBlock e => e.title, _ => '' };
          sb.writeln('![${title.replaceAll('[', '(').replaceAll(']', ')')}](assets/$name)\n');
          if (b is MapBlock && b.note != null) sb.writeln('*$b.note*\n');
        }
      }
    }
    return (sb.toString(), [assets.path]);
  }
}
