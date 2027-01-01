import 'dart:io';

import 'package:test/test.dart';
import 'package:wb_decoder/wb_decoder.dart';

/// 回归测试：以 371 年档（私有测试集，不入库）为准。
/// 路径通过环境变量 WB_TEST_DIR 指定；未设置则跳过。
void main() {
  final dir = Platform.environment['WB_TEST_DIR'];
  if (dir == null || !Directory(dir).existsSync()) {
    print('跳过回归测试：未设置 WB_TEST_DIR（私有测试集不入库）');
    return;
  }
  final bundles = SaveBundle.resolve([dir]);
  late SaveBundle s371;
  setUpAll(() {
    // 找人口 4487 的 371 年档
    for (final b in bundles) {
      final w = SaveReader.readJson(b.mapPath);
      final pop = (w['actors_data'] as List).where((a) => (a as Map)['civ_kingdom_id'] != null).length;
      if (pop == 4487) s371 = b;
    }
  });

  test('存档配对：按导出时间聚类，得到多档且每档含统计库', () {
    expect(bundles.length, greaterThanOrEqualTo(7));
    for (final b in bundles) {
      expect(File(b.statsPath).existsSync(), isTrue);
    }
  });

  test('wbox 解压为 JSON，顶层键齐全', () {
    final w = SaveReader.readJson(s371.mapPath);
    for (final k in SchemaGuard.requiredTopKeys) {
      expect(w.containsKey(k), isTrue, reason: '缺 $k');
    }
    expect(w['saveVersion'], 17);
  });

  test('371 年黄金数据：人口 4487、43 国、80 城、29 辖区', () {
    final w = SaveReader.readJson(s371.mapPath);
    final pop = (w['actors_data'] as List).where((a) => (a as Map)['civ_kingdom_id'] != null).length;
    expect(pop, 4487);
    expect((w['kingdoms'] as List).length, 43);
    expect((w['cities'] as List).length, 80);
    final regions = RegionData.fromMapJson(w);
    expect(regions.records.length, 29);
    expect(regions.warnings, isEmpty);
  });

  test('辖区像素图：960×832，值 1（海）= 400,568 像素，取值 1..29', () {
    final w = SaveReader.readJson(s371.mapPath);
    final r = RegionData.fromMapJson(w);
    expect(r.map, isNotNull);
    final m = r.map!;
    expect(m.values.length, 798720);
    final px = m.pixelCounts();
    expect(px[1], 400568);
    expect(px.keys.length, 29);
    expect(r.records.first.id, 1); // 第一行 = 海
    // 表中像素数与前 5 块一致（已知事实）
    expect(r.records[0].pixelCount, 400568);
    expect(r.records[1].pixelCount, px[2]);
  });

  test('城市按像素图归辖区：辖区 15 含乔罗夫、吉尼尔', () {
    final w = SaveReader.readJson(s371.mapPath);
    final r = RegionData.fromMapJson(w);
    double cx(Map c, String k) {
      final zs = (c['zones'] as List).cast<Map>();
      return zs.map((z) => (z[k] as num).toDouble()).reduce((a, b) => a + b) / zs.length;
    }
    for (final c in (w['cities'] as List).cast<Map>()) {
      if (c['name'] == '乔罗夫' || c['name'] == '吉尼尔') {
        expect(r.regionAt(cx(c, 'x'), cx(c, 'y'))!.ordinal, 15, reason: '${c['name']} 应属辖区 15');
      }
    }
  });

  test('统计库：年度表自动选择、序列升序、事件日志可读', () {
    final db = StatsDb.open(s371.statsPath);
    expect(db.yearlyTable('Kingdom'), 'KingdomYearly1');
    expect(db.yearlyTable('World'), 'WorldYearly1');
    final kd = db.all('KingdomData');
    expect(kd.length, greaterThan(0));
    final t = db.yearlyTable('Kingdom')!;
    final s = db.series(t, (kd.first['id'] as int));
    for (var i = 1; i < s.length; i++) {
      expect((s[i]['year'] as double) >= (s[i - 1]['year'] as double), isTrue);
    }
    final ev = db.logEvents(limit: 5);
    expect(ev, isNotEmpty);
    expect(ev.first.year, inInclusiveRange(370, 373));
    db.close();
  });

  test('模组字段：人名、建城、生态、账本、在位史', () {
    final w = SaveReader.readJson(s371.mapPath);
    final cities = (w['cities'] as List).cast<Map>();
    final als = cities.firstWhere((c) => c['name'] == '阿尔哈里塔赫');
    final f = Mod.cityFoundingInfo(als);
    expect(f.year, 1); // 1 年建（ticks 33.7 → 0.56 年，四舍五入）
    expect(f.mother, isNull);
    final eco = Mod.ecoMix(als);
    expect(eco['grass'], closeTo(0.67262, 1e-5));
    final bam = (w['kingdoms'] as List).cast<Map>().firstWhere((k) => k['name'] == '巴姆贝西王国');
    final reigns = Mod.reigns(bam);
    expect(reigns, isNotEmpty);
    expect(reigns.first['name'], isNotNull);
    expect(Mod.eraName(bam), isNotNull);
    expect(Mod.ledger(bam), isNotEmpty);
    final actors = (w['actors_data'] as List).cast<Map>();
    final king = actors.firstWhere((a) => a['id'] == bam['kingID']);
    expect(Mod.personName(king), '胡达希巴·法拉赫');
  });

  test('SchemaGuard：版本探测、无告警', () {
    final g = SchemaGuard();
    final meta = s371.metaPath != null ? SaveReader.readJson(s371.metaPath!) : null;
    g.inspectMeta(meta);
    expect(g.saveVersion, '17');
    final j = g.toJson();
    expect(j['warnings'], isEmpty);
  });
}
