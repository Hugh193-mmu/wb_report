import 'dart:io';

import 'package:wb_decoder/wb_decoder.dart';
import 'package:wb_model/wb_model.dart';

import 'blocks.dart';

/// 报告总装：各领域分析器独立成函数，可单独启停。
List<Chapter> buildChapters(WorldSnapshot s, {Set<String> skip = const {}}) {
  final chapters = <Chapter>[];
  if (!skip.contains('overview')) chapters.add(overviewChapter(s));
  if (!skip.contains('politics')) chapters.add(politicsChapter(s));
  if (!skip.contains('wars')) chapters.add(warsChapter(s));
  if (!skip.contains('regions')) chapters.add(regionsChapter(s));
  if (!skip.contains('health')) chapters.add(healthChapter(s));
  if (!skip.contains('history')) chapters.add(historyChapter(s));
  chapters.add(appendixChapter(s));
  return chapters;
}

// ───────────────────────── 第一部分 世界总览 ─────────────────────────
Chapter overviewChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final allianceName = {for (final a in s.alliances) a['id'] as int: a['name'] as String? ?? '同盟'};
  final wYearly = worldYearly(s);
  final live = s.ongoingWars().length;
  blocks.add(TableBlock(
    ['指标', '数值', '说明'],
    [
      ['存档年份', '${s.year} 年', '按人物最新 created_time 换算（60 ticks = 1 年）'],
      ['世界人口', Fmt.n(s.population), '现存且有国籍的人物数'],
      ['国家', '${s.kingdoms.length}', '含 1 人国与无国王国'],
      ['城市', '${s.cities.length}', ''],
      ['战争', '${s.wars.length}（进行中 $live）', '未记录结束时间即视为进行中，含"僵尸战争"'],
      ['同盟', '${s.alliances.length}', ''],
      ['宗教 / 文化 / 氏族 / 家族', '${s.religions.length} / ${s.cultures.length} / ${s.clans.length} / ${s.families.length}', ''],
      ['辖区（模组）', '${s.regions.records.length}（含海）', s.regions.map == null ? '无像素图，边界不可用' : '像素级边界已解码'],
    ],
  ));

  // 世界人口曲线
  final pop = points(wYearly, 'population_civ');
  if (pop.isNotEmpty) {
    final plague = points(wYearly, 'deaths_plague');
    blocks.add(ChartLine('世界人口与疫死（统计库 WorldYearly）', [
      LineSeries('人口', pop),
      if (plague.isNotEmpty) LineSeries('疫死（当年）', plague),
    ], yLabel: '人'));
  }

  // 国家排行 + TOP7 人口曲线
  final ranked = s.kingdoms.map((k) => (k, s.kingdomPop(k['id'] as int))).toList()..sort((a, b) => b.$2.compareTo(a.$2));
  blocks.add(TableBlock(
    ['排名', '国家', '人口', '占比', '城市', '国王', '同盟', '宗教', '文化', '建国'],
    [
      for (var i = 0; i < ranked.length; i++)
        [
          '${i + 1}',
          ranked[i].$1['name'],
          Fmt.n(ranked[i].$2),
          Fmt.pct(s.population == 0 ? null : ranked[i].$2 / s.population),
          '${s.kingdoms.length > 0 ? s.cities.where((c) => c['kingdomID'] == ranked[i].$1['id']).length : 0}',
          s.personName(ranked[i].$1['kingID'] is int ? ranked[i].$1['kingID'] as int : null),
          allianceName[ranked[i].$1['allianceID']] ?? '—',
          s.religionName(ranked[i].$1['id_religion'] as int?) ?? '—',
          s.cultureName(ranked[i].$1['id_culture'] as int?) ?? '—',
          '${Fmt.ModYears((ranked[i].$1['created_time'] as num?) ?? 0)}',
        ],
    ],
    note: '人口按现存人物计；"建국" = 建国年份。',
  ));
  final top = ranked.take(7).where((e) => e.$2 > 0).toList();
  final series = <LineSeries>[];
  for (final (k, _) in top) {
    final p = points(kingdomYearly(s, k['id'] as int, ['population']), 'population');
    if (p.length > 1) series.add(LineSeries(k['name'] as String, p));
  }
  if (series.isNotEmpty) blocks.add(ChartLine('TOP7 国家人口曲线（KingdomYearly）', series, yLabel: '人'));

  // 宗教/文化分布
  final rel = s.populationByActorField('religion');
  final cul = s.populationByActorField('culture');
  blocks.add(ChartPie('宗教分布（现存人口）', [
    for (final e in rel.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) PieSlice(s.religionName(e.key) ?? '无/未知(${e.key})', e.value.toDouble()),
  ]));
  blocks.add(ChartPie('文化分布（现存人口）', [
    for (final e in cul.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) PieSlice(s.cultureName(e.key) ?? '无/未知(${e.key})', e.value.toDouble()),
  ]));
  blocks.add(MapBlock('世界地图：辖区（模组按地形划分）与城市', kind: 'regions', width: s.regions.map?.width ?? 120, height: s.regions.map?.height ?? 104, note: s.regions.map == null ? '无像素图' : '点 = 城市（大小 = 人口）；y 小为南'));
  return Chapter('一、世界总览', blocks, anchor: 'overview');
}

// ───────────────────────── 第二部分 政治 ─────────────────────────
Chapter politicsChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final allianceName = {for (final a in s.alliances) a['id'] as int: a['name'] as String? ?? '同盟'};
  final allianceMembers = <int, List<String>>{};
  for (final k in s.kingdoms) {
    final a = k['allianceID'];
    if (a is int) allianceMembers.putIfAbsent(a, () => []).add(k['name'] as String);
  }
  blocks.add(Heading('现行君主与政体'));
  blocks.add(TableBlock(
    ['国家', '政体(模组)', '现任君主', '在位自', '年号', '首都', '人口', '同盟', '声望', '王位空悬'],
    [
      for (final k in s.kingdoms.toList()..sort((a, b) => s.kingdomPop(b['id'] as int).compareTo(s.kingdomPop(a['id'] as int))))
        [
          k['name'],
          '${Mod.modValue(k, Mod.kingdomGov) ?? k['gov'] ?? k['government'] ?? '—'}',
          k['kingID'] == null ? '—' : s.personName(k['kingID'] as int),
          k['kingID'] == null ? '—' : '${Fmt.ModYears(s.actorsById[k['kingID']]?['created_time'] as num? ?? 0)}',
          Mod.eraName(k) ?? '—',
          s.cityName(k['capitalID'] as int?),
          Fmt.n(s.kingdomPop(k['id'] as int)),
          allianceName[k['allianceID'] as int?] ?? '—',
          Fmt.n(k['renown']),
          k['kingID'] == null ? '是' : '',
        ],
    ],
    note: '"政体" 取模组 vd_ttl_gov；"在位自" 用国王的 created_time 近似。"王位空悬" = 存档中无 kingID（如马努巴国）。',
  ));
  blocks.add(Heading('同盟'));
  blocks.add(TableBlock(['同盟', '建于', '成员'], [
    for (final a in s.alliances)
      [a['name'] ?? '?', '${Fmt.ModYears((a['created_time'] as num?) ?? 0)}', allianceMembers[a['id']]?.join('、') ?? '（存档未记录成员）'],
  ], note: '同盟记录本身不带成员表，成员按各国的 allianceID 反查。'));

  blocks.add(Heading('君主更替史（模组 vd_ttl_hist，按人口前 6 国）'));
  final top = s.kingdoms.map((k) => (k, s.kingdomPop(k['id'] as int))).toList()..sort((a, b) => b.$2.compareTo(a.$2));
  for (final (k, _) in top.take(6)) {
    final reigns = Mod.reigns(k);
    if (reigns.isEmpty) continue;
    blocks.add(Paragraph('**${k['name']}**（现任年号：${Mod.eraName(k)}）'));
    blocks.add(TableBlock(['序', '君主', '在位', '年号', '结局', '谥号/庙号', '功过分', '战', '胜'], [
      for (final r in reigns.take(40))
        [
          '${r['n'] ?? ''}',
          '${r['name'] ?? ''}${r['cn'] != null ? '（${r['cn']}）' : ''}',
          Fmt.years(r['t0'] as num?, r['t1'] as num?),
          '${r['era'] ?? ''}',
          _fateZh('${r['fate'] ?? ''}'),
          '${r['tpl'] ?? ''}${r['post'] ?? ''}',
          '${r['merit'] ?? ''}',
          '${r['wp'] ?? r['wc'] ?? ''}',
          '${r['ww'] ?? ''}',
        ],
    ]));
  }
  blocks.add(Callout('字段含义（模组）：t0/t1 在位起止年；era 年号；fate 结局；post 谥号；tpl 庙号；merit 功过分；wc/ww/ww 为战争统计（含义以模组说明为准）。', kind: 'note'));

  blocks.add(Heading('国家账本（模组 vd_ledger_log，近 20 条）'));
  final ledgerRows = <List<Object?>>[];
  for (final (k, _) in top.take(6)) {
    for (final e in Mod.ledger(k).take(20)) {
      ledgerRows.add([e.year, k['name'], e.type, e.target, e.amount]);
    }
  }
  ledgerRows.sort((a, b) => (b[0] as int).compareTo(a[0] as int));
  blocks.add(TableBlock(['年', '国家', '类型', '对象', '金额'], ledgerRows.take(40).toList(), note: '类型为模组键（如 vd_ledger_reparations_paid 赔款、vd_ledger_tax 税、vd_ledger_vassal_joined 附庸加入）。'));
  return Chapter('二、政治', blocks, anchor: 'politics');
}

String _fateZh(String f) {
  switch (f) {
    case 'died':
      return '善终';
    case 'slain':
      return '战死/被杀';
    case 'abdicated':
      return '退位';
    case 'deposed':
      return '被废';
    default:
      return f.isEmpty ? '在位/未知' : f;
  }
}

// ───────────────────────── 第三部分 战争 ─────────────────────────
Chapter warsChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final ongoing = s.ongoingWars();
  blocks.add(TableBlock(['开战年', '战争', '攻方', '守方', '累计死亡'], [
    for (final w in ongoing.take(40))
      [
        '${Fmt.ModYears((w['created_time'] as num?) ?? 0)}',
        w['name'] ?? '?',
        s.warSide(w, 'list_attackers').join('、'),
        s.warSide(w, 'list_defenders').join('、'),
        Fmt.n(w['total_deaths']),
      ],
  ], note: '"累计死亡" 为存档 total_deaths 字段；已亡国参战方仍会列出。'));
  final all = s.wars.toList()..sort((a, b) => ((b['total_deaths'] as num?) ?? 0).compareTo((a['total_deaths'] as num?) ?? 0));
  final big = all.where((w) => ((w['total_deaths'] as num?) ?? 0) > 0).take(12).toList();
  if (big.isNotEmpty) {
    blocks.add(ChartBar('历代大战（按累计死亡，TOP12）', [
      for (final w in big) '${Fmt.ModYears((w['created_time'] as num?) ?? 0)} ${w['name']}'
    ], [for (final w in big) ((w['total_deaths'] as num?) ?? 0).toDouble()], horizontal: true, valueLabel: '死亡'));
  }
  // 战争年度（统计库）
  final wt = s.stats.yearlyTable('War');
  if (wt != null) {
    final rows = s.stats.query('select timestamp, sum(deaths) as d, count(*) as n from "$wt" group by timestamp order by timestamp');
    final pts = [for (final r in rows) (x: (r['timestamp'] as num).toDouble(), y: ((r['d'] as num?) ?? 0).toDouble())];
    if (pts.length > 1) blocks.add(ChartLine('战争死亡（统计库 WarYearly，按年合计）', [LineSeries('死亡', pts)], yLabel: '人'));
  }
  blocks.add(MapBlock('地图：各国现存地盘（按城市归属着色）', kind: 'kingdoms', width: s.regions.map?.width ?? 120, height: s.regions.map?.height ?? 104, note: '每格按最近城市的国家着色，仅供看势力范围'));
  return Chapter('三、战争', blocks, anchor: 'wars');
}

// ───────────────────────── 第六部分 地理与辖区 ─────────────────────────
Chapter regionsChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final cultName = {for (final c in s.cultures) c['id'] as int: c['name'] as String? ?? '文化${c['id']}'};
  final byReg = s.citiesByRegionOrdinal();
  final counts = s.regions.map?.tileCounts() ?? const <int, int>{};
  final rows = <List<Object?>>[];
  for (final r in s.regions.records) {
    final cs = byReg[r.ordinal] ?? [];
    final pop = cs.fold(0, (a, c) => a + s.cityPop(c['id'] as int));
    rows.add([
      r.isSea ? '海' : '${r.ordinal}',
      '${r.id}',
      Fmt.n(counts[r.ordinal]),
      r.isSea ? '—' : '${Fmt.pct(counts[r.ordinal] == null ? null : (counts[r.ordinal]! / (counts.values.fold(0, (a, b) => a + b) - (counts[1] ?? 0))))}',
      r.zoneCode?.toString() ?? '—',
      r.cultureId == null || r.cultureId == 0 ? '—' : cultName[r.cultureId] ?? '未知文化${r.cultureId}',
      '${r.lastEditYear ?? ''}',
      s.regions.weather[r.id] == null ? '—' : '类型${s.regions.weather[r.id]!.type} 强度${s.regions.weather[r.id]!.intensity}',
      '${cs.length}',
      Fmt.n(pop),
      cs.map((c) => c['name']).take(4).join('、'),
    ]);
  }
  blocks.add(TableBlock(
    ['辖区', '模组ID', '格数', '陆地占比', '气候码', '文化标签', '建档年', '天气', '城数', '人口', '主要城市'],
    rows,
    note: '格数/占比按像素图实测；"文化标签" 为模组记录的祖地文化；建档年 366 表示该辖区为 366 年重划；天气类型号需在游戏内对照图例。人口 0 的辖区可能是海岸城市中心像素落海所致。',
  ));
  blocks.add(MapBlock('辖区边界图', kind: 'regions', width: s.regions.map?.width ?? 120, height: s.regions.map?.height ?? 104));

  blocks.add(Heading('城市总表'));
  final cityRows = <List<Object?>>[];
  final citiesSorted = s.cities.toList()..sort((a, b) => s.cityPop(b['id'] as int).compareTo(s.cityPop(a['id'] as int)));
  for (final c in citiesSorted) {
    final p = s.cityPos(c);
    final reg = s.cityRegion(c);
    final f = Mod.cityFoundingInfo(c);
    final eco = Mod.ecoMix(c);
    final ecoTop = (eco.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(2).map((e) => '${e.key}${(e.value * 100).round()}%').join(' ');
    cityRows.add([
      c['name'],
      p == null ? '—' : '(${p.x.round()},${p.y.round()})',
      Fmt.n(s.cityPop(c['id'] as int)),
      s.kingdomName(c['kingdomID'] as int?),
      c['leaderID'] == null ? '—' : s.personName(c['leaderID'] as int),
      reg == null ? '—' : (reg.isSea ? '海' : '${reg.ordinal}'),
      '${f.year ?? '—'}',
      f.mother ?? '独立建城',
      ecoTop,
      '${Mod.firstTradeYear(c) ?? '—'}',
      Mod.exonyms(c).values.toSet().join('/').isEmpty ? '—' : Mod.exonyms(c).values.toSet().join('/'),
    ]);
  }
  blocks.add(TableBlock(['城市', '坐标(格)', '人口', '国家', '领主', '辖区', '建城年', '母城(殖民来源)', '生态', '首次外记', '他文化称呼'], cityRows,
      note: '"母城" 来自模组 city-origin.foundedAs（谁派的移民建城）；"首次外记" = 首次与他文化贸易/被记载的年份。坐标 y 小为南。'));

  // 殖民谱系
  final gene = <String, List<String>>{};
  for (final c in s.cities) {
    final m = Mod.cityFoundingInfo(c).mother;
    if (m != null) gene.putIfAbsent(m, () => []).add('${c['name']}(${Mod.cityFoundingInfo(c).year ?? '?'})');
  }
  final geneEntries = gene.entries.toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
  blocks.add(Heading('殖民谱系（母城 → 子城）'));
  blocks.add(TableBlock(['母城', '子城数', '子城（建城年）'], [for (final e in geneEntries) [e.key, '${e.value.length}', e.value.join('、')]]));

  // 生态构成
  final ecoAgg = <String, double>{};
  for (final c in s.cities) {
    for (final e in Mod.ecoMix(c).entries) ecoAgg[e.key] = (ecoAgg[e.key] ?? 0) + e.value * s.cityPop(c['id'] as int);
  }
  final ecoTotal = ecoAgg.values.fold(0.0, (a, b) => a + b);
  if (ecoTotal > 0) {
    blocks.add(ChartBar('城市生态构成（人口加权）', [for (final e in ecoAgg.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) e.key], [for (final e in ecoAgg.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) e.value / ecoTotal], valueLabel: '占比'));
  }
  return Chapter('四、地理与辖区', blocks, anchor: 'regions');
}

// ───────────────────────── 瘟疫与健康 ─────────────────────────
Chapter healthChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final wy = worldYearly(s);
  final plague = points(wy, 'deaths_plague');
  final infected = points(wy, 'infected');
  blocks.add(ChartLine('世界疫死与感染（WorldYearly）', [
    if (plague.isNotEmpty) LineSeries('疫死（当年）', plague),
    if (infected.isNotEmpty) LineSeries('感染人数', infected),
  ], yLabel: '人'));
  if (plague.isNotEmpty) {
    var peak = plague.first;
    var total = 0.0;
    var first = plague.first.x, last = plague.last.x;
    for (final p in plague) {
      if (p.y > peak.y) peak = p;
      if (p.y > 0) total += p.y;
    }
    final active = plague.where((p) => p.y > 0).toList();
    if (active.isNotEmpty) {
      first = active.first.x;
      last = active.last.x;
    }
    blocks.add(Paragraph('统计库记录：疫死累计 **${total.round()}** 人，峰值 **${peak.y.round()}** 人/年（${peak.x.round()} 年），有疫死的年份范围 ${first.round()}–${last.round()} 年。'));
  }
  // 城市疫死
  final cityPlague = <(String, int)>[];
  for (final c in s.cities) {
    final rows = cityYearly(s, c['id'] as int, ['deaths_plague']);
    final sum = rows.fold(0, (a, r) => a + (((r['deaths_plague'] as num?) ?? 0).toInt()));
    if (sum > 0) cityPlague.add((c['name'] as String, sum));
  }
  cityPlague.sort((a, b) => b.$2.compareTo(a.$2));
  if (cityPlague.isNotEmpty) {
    blocks.add(ChartBar('城市疫死累计（TOP15）', [for (final e in cityPlague.take(15)) e.$1], [for (final e in cityPlague.take(15)) e.$2.toDouble()], horizontal: true, valueLabel: '人'));
    final topCity = cityPlague.first;
    final rows = cityYearly(s, s.cities.firstWhere((c) => c['name'] == topCity.$1)['id'] as int, ['deaths_plague', 'population']);
    blocks.add(ChartLine('重灾区 ${topCity.$1}：人口与疫死', [
      LineSeries('人口', points(rows, 'population')),
      LineSeries('疫死', points(rows, 'deaths_plague')),
    ], yLabel: '人'));
  }
  // 国家疫死
  final kd = <(String, int)>[];
  for (final k in s.kingdoms) {
    final rows = kingdomYearly(s, k['id'] as int, ['deaths_plague']);
    final sum = rows.fold(0, (a, r) => a + (((r['deaths_plague'] as num?) ?? 0).toInt()));
    if (sum > 0) kd.add((k['name'] as String, sum));
  }
  kd.sort((a, b) => b.$2.compareTo(a.$2));
  if (kd.isNotEmpty) blocks.add(TableBlock(['国家', '疫死累计（存续期间）'], [for (final e in kd.take(12)) [e.$1, '${e.$2}']], note: '已灭亡国家的疫死不在 KingdomYearly 中（表只含现存国家）。'));
  blocks.add(Callout('疫死口径：WorldYearly.deaths_plague 为当年死于瘟疫的人数；感染人数见 infected 列。统计库只对现存实体保留序列，亡国的损失只能从编年日志推断。', kind: 'note'));
  return Chapter('五、瘟疫与健康', blocks, anchor: 'health');
}

// ───────────────────────── 历史 ─────────────────────────
Chapter historyChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final ev = s.stats.logEvents(limit: 2000);
  if (ev.isEmpty) {
    blocks.add(Callout('统计库无 WorldLogMessage（旧版存档）。', kind: 'warn'));
    return Chapter('六、历史年表', blocks, anchor: 'history');
  }
  final counts = <String, int>{};
  for (final e in ev) {
    counts[e.assetId] = (counts[e.assetId] ?? 0) + 1;
  }
  final cs = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  blocks.add(Paragraph('事件日志共 ${ev.length} 条（统计库保留最近 2000 条），时间范围 ${ev.last.year.round()}–${ev.first.year.round()} 年。'));
  blocks.add(ChartBar('事件类型分布', [for (final e in cs.take(15)) e.key], [for (final e in cs.take(15)) e.value.toDouble()], horizontal: true));
  final important = {
    'kingdom_destroyed': '国家灭亡',
    'king_new': '新君即位',
    'king_killed': '国王被杀',
    'king_dead': '国王去世',
    'city_new': '新城建立',
    'kingdom_new': '新国家建立',
    'diplomacy_war_ended': '战争结束',
    'diplomacy_war_started': '战争爆发',
  };
  final picked = ev.where((e) => important.containsKey(e.assetId)).toList();
  blocks.add(Heading('大事记（灭亡/建国/新君/新城/战争，最近 60 条）'));
  blocks.add(TableBlock(['年', '事件', '对象', '补充'], [
    for (final e in picked.take(60))
      ['${e.year.round()}', important[e.assetId] ?? e.assetId, e.special1 ?? '', [e.special2, e.special3].whereType<String>().join(' / ')],
  ], note: '统计库只保留最近 2000 条日志，更早历史需 chronicle.dat（结构未破译）。'));
  // 亡国名录
  final destroyed = ev.where((e) => e.assetId == 'kingdom_destroyed').toList();
  if (destroyed.isNotEmpty) {
    blocks.add(Heading('日志期内的亡国'));
    blocks.add(TableBlock(['年', '国家'], [for (final e in destroyed) ['${e.year.round()}', e.special1 ?? '']]));
  }
  return Chapter('六、历史年表', blocks, anchor: 'history');
}

// ───────────────────────── 附录 ─────────────────────────
Chapter appendixChapter(WorldSnapshot s) {
  final g = s.guard.toJson();
  final files = [s.bundle.mapPath, s.bundle.statsPath, if (s.bundle.metaPath != null) s.bundle.metaPath!, if (s.bundle.chroniclePath != null) s.bundle.chroniclePath!];
  return Chapter('附录·解析说明', [
    Heading('文件与版本'),
    TableBlock(['文件', '字节'], [
      for (final f in files) [f.split(RegExp(r'[/\\]')).last, '${File(f).lengthSync()}'],
    ]),
    TableBlock(['项目', '值'], [
      ['存档 saveVersion', '${g['saveVersion']}'],
      ['游戏/地图版本', '${g['gameVersion']}'],
      ['启用模组', '${(g['mods'] as Map).entries.map((e) => '${e.key}${e.value == '' ? '' : ' ${e.value}'}').join('; ')}'],
      ['chronicle.dat', s.chronicle == null ? '无' : '${s.chronicle}'],
    ]),
    Heading('口径说明'),
    const Paragraph('- 年份：60 ticks = 1 年；存档年份取人物最新 created_time。\n- 坐标：格（8 像素 = 1 格），x 向东，**y 小为南**（与游戏画面一致）。\n- 辖区边界：来自模组 `vd_region3_tiles` 像素图（1 字节头 + raw-deflate + varint 行程编码）；值 1 为海。\n- "进行中战争" = 未记录结束时间，含一方已亡的僵尸战争。\n- 统计库序列只含现存实体；亡国数据只能从日志推断。'),
    Heading('解析告警'),
    Callout((g['warnings'] as List).isEmpty ? '无告警。' : (g['warnings'] as List).join('\n'), kind: 'warn'),
    Heading('未知/推测字段（不作为结论）'),
    const Paragraph('- 辖区表 f11（指标 250–350）、f19、f12–f14 三组计数器：语义未确认，报告不展示。\n- 天气类型号：模组未存图例。\n- chronicle.dat（CHRN v4）：仅解析头部，主体结构未破译。'),
  ], anchor: 'appendix');
}

