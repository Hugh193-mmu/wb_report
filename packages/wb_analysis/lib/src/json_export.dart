import 'blocks.dart';

/// 报告 → 结构化 JSON（给 CLI 的 --json 用）。图表只导数据，不导 SVG。
/// 字段：章节 {id,title,blocks:[{type,...}]}。
Map<String, Object?> reportToJson(Report r) => {
      'title': r.title,
      'generatedAt': r.generatedAt.toIso8601String(),
      'year': r.year,
      'snapshotLabel': r.snapshotLabel,
      'toolVersion': Fmt.version,
      'highlights': [for (final h in r.highlights) {'label': h.label, 'value': h.value}],
      'chapters': [for (final c in r.chapters) {'id': c.id, 'title': c.title, 'blocks': [for (final b in c.blocks) _block(b)]}],
    };

Map<String, Object?> _block(Block b) {
  switch (b) {
    case Heading():
      return {'type': 'heading', 'text': b.text};
    case Paragraph():
      return {'type': 'paragraph', 'text': b.text};
    case Callout():
      return {'type': 'callout', 'kind': b.kind, 'text': b.text};
    case TableBlock():
      return {
        'type': 'table',
        'headers': b.headers,
        'rows': [for (final row in b.rows) row.map((v) => v ?? '').toList()],
        if (b.note != null) 'note': b.note,
      };
    case ChartLine():
      return {
        'type': 'line',
        'title': b.title,
        'xLabel': b.xLabel,
        'yLabel': b.yLabel,
        'series': [
          for (final s in b.series)
            {'name': s.name, 'dash': s.dash, 'points': [for (final p in s.points) {'x': p.x, 'y': p.y}]},
        ],
      };
    case ChartBar():
      return {
        'type': 'bar',
        'title': b.title,
        'categories': b.categories,
        'values': b.values,
        'horizontal': b.horizontal,
        if (b.valueLabel.isNotEmpty) 'valueLabel': b.valueLabel,
      };
    case ChartPie():
      return {
        'type': 'pie',
        'title': b.title,
        'slices': [for (final s in b.slices) {'name': s.name, 'value': s.value, if (s.color != null) 'color': s.color}],
      };
    case MapBlock():
      return {'type': 'map', 'kind': b.kind, 'title': b.title, 'width': b.width, 'height': b.height, if (b.note != null) 'note': b.note};
    default:
      return {'type': 'unknown'};
  }
}
