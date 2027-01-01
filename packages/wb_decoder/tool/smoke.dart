// 冒烟测试：对一组存档文件跑通全部解码器，打印关键计数。
// 用法：dart run tool/smoke.dart <存档目录或文件...>
import 'dart:io';

import 'package:wb_decoder/wb_decoder.dart';

void main(List<String> args) {
  final bundles = SaveBundle.resolve(args.isEmpty ? ['.'] : args);
  if (bundles.isEmpty) {
    stderr.writeln('未找到可配对的存档（需要 *_map.wbox|wbax + *_map_stats.s3db）');
    exit(2);
  }
  for (final b in bundles) {
    final guard = SchemaGuard();
    final t0 = DateTime.now();
    Map<String, dynamic>? meta;
    if (b.metaPath != null) {
      meta = SaveReader.readJson(b.metaPath!);
      guard.inspectMeta(meta);
    }
    final world = SaveReader.readJson(b.mapPath);
    guard.inspectWorld(world);
    final regions = RegionData.fromMapJson(world);
    guard.warnings.addAll(regions.warnings);
    final stats = StatsDb.open(b.statsPath);
    final pop = (world['actors_data'] as List).where((a) => (a as Map)['civ_kingdom_id'] != null).length;
    print('=== ${b.label}');
    print('  saveVersion=${guard.saveVersion} 地图 ${world['width']}x${world['height']}(chunk) 人口=$pop 城市=${(world['cities'] as List).length} 国家=${(world['kingdoms'] as List).length} 战争=${(world['wars'] as List).length} 同盟=${(world['alliances'] as List).length}');
    var mapInfo = '无';
    if (regions.map != null) {
      final m = regions.map!;
      var max = 0;
      for (final v in m.values) {
        if (v > max) max = v;
      }
      mapInfo = '${m.pixelWidth}x${m.pixelHeight} len=${m.values.length} max=$max';
    }
    print('  辖区=${regions.records.length} 像素图=$mapInfo 天气=${regions.weather.length}');
    if (regions.map != null) {
      final entries = regions.map!.pixelCounts().entries.toList();
      entries.sort((a, b) => b.value.compareTo(a.value));
      print('  像素统计前3: ${entries.take(3).map((e) => '${e.key}:${e.value}').join(' ')}');
    }
    print('  统计库表=${stats.tables.length} 实体=${stats.entityKinds.join(',')}');
    final kt = stats.yearlyTable('Kingdom');
    final wt = stats.yearlyTable('World');
    print('  KingdomYearly=$kt WorldYearly=$wt');
    if (wt != null) {
      final w = stats.all(wt, orderBy: 'timestamp');
      if (w.isNotEmpty) {
        final l = w.last;
        print('  世界最后记录: year=${l['timestamp']} pop=${l['population_civ']} kingdoms=${l['kingdoms']} cities=${l['cities']} deaths_plague=${l['deaths_plague']} infected=${l['infected']}');
      }
    }
    final ev = stats.logEvents(limit: 3);
    print('  最近事件: ${ev.map((e) => '${e.assetId}@${e.year.toStringAsFixed(0)}').join(' | ')}');
    if (b.chroniclePath != null) print('  chronicle: ${SaveReader.readChronicle(b.chroniclePath!)}');
    print('  告警=${guard.warnings} 缺失=${guard.missing}');
    stats.close();
    print('  耗时 ${DateTime.now().difference(t0).inMilliseconds} ms');
  }
}
