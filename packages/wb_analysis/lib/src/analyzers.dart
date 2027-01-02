import 'dart:io';

import 'package:wb_decoder/wb_decoder.dart';
import 'package:wb_model/wb_model.dart';

import 'blocks.dart';
import 'society.dart';
import 'zh.dart';

/// 报告总装：各领域分析器独立成函数，可单独启停。
/// [full] 为 true 时不截断长表（名人档案、历代统治者）。
List<Chapter> buildChapters(WorldSnapshot s, {Set<String> skip = const {}, bool full = false}) {
  final chapters = <Chapter>[];
  if (!skip.contains('overview')) chapters.add(overviewChapter(s));
  if (!skip.contains('politics')) chapters.add(politicsChapter(s, full: full));
  if (!skip.contains('society')) chapters.add(societyChapter(s, full: full));
  if (!skip.contains('wars')) chapters.add(warsChapter(s));
  if (!skip.contains('regions')) chapters.add(regionsChapter(s));
  if (!skip.contains('health')) chapters.add(healthChapter(s));
  if (!skip.contains('history')) chapters.add(historyChapter(s));
  chapters.add(appendixChapter(s));
  return chapters;
}

/// 特质列表 → 中文化。
String traitsZh(Object? raw) {
  if (raw is! List || raw.isEmpty) return '—';
  final parts = raw.whereType<String>().map(Zh.token).toList();
  return parts.isEmpty ? '—' : parts.join('、');
}

/// 死因分布（mapStats.deaths_*），按人数降序。
List<({String key, String name, num n, double share})> deathCauses(WorldSnapshot s) {
  final ms = s.mapStats;
  if (ms == null) return [];
  final out = <({String key, String name, num n, double share})>[];
  final items = <(String, String, num)>[];
  for (final e in ms.entries) {
    if (!e.key.startsWith('deaths_') || e.value is! num) continue;
    final k = e.key.substring(7);
    items.add((k, Zh.death(k), e.value as num));
  }
  final total = items.fold<num>(0, (a, b) => a + b.$3);
  for (final (k, name, n) in items) {
    out.add((key: k, name: name, n: n, share: total == 0 ? 0 : n / total));
  }
  out.sort((a, b) => b.n.compareTo(a.n));
  return out;
}

/// 世界累计统计（mapStats 的 camelCase 计数）。
const Map<String, String> _worldStatNames = {
  'kingdomsCreated': '建国', 'kingdomsDestroyed': '灭国', 'citiesCreated': '建城', 'citiesDestroyed': '毁城',
  'citiesConquered': '征服城市', 'citiesRebelled': '城市叛乱', 'warsStarted': '宣战', 'peacesMade': '议和',
  'plotsStarted': '阴谋发起', 'plotsSucceeded': '阴谋得逞', 'culturesCreated': '文化创建', 'culturesForgotten': '文化失传',
  'religionsCreated': '宗教创建', 'religionsForgotten': '宗教失传', 'languagesCreated': '语言创建', 'languagesForgotten': '语言失传',
  'subspeciesCreated': '人种产生', 'creaturesBorn': '生物出生', 'deaths': '死亡', 'booksWritten': '成书', 'booksRead': '读书',
  'booksBurnt': '焚书', 'alliancesMade': '结盟', 'alliancesDissolved': '同盟解散',
};

// ───────────────────────── 第一部分 世界总览 ─────────────────────────
Chapter overviewChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final allianceName = {for (final a in s.alliances) a['id'] as int: a['name'] as String? ?? '同盟'};
  final wYearly = worldYearly(s);
  final live = s.ongoingWars().length;
  blocks.add(TableBlock(
    ['指标', '数值', '说明'],
    [
      ['存档年份', '${s.year} 年', '按人物最新出生时间换算（60 tick = 1 年）'],
      ['世界人口', Fmt.n(s.population), '现存且有国籍的人物数'],
      ['国家', '${s.kingdoms.length}', '含 1 人国与无国王国'],
      ['城市', '${s.cities.length}', ''],
      ['战争', '${s.wars.length}（进行中 $live）', '未记录结束时间即视为进行中，含一方已亡的"僵尸战争"'],
      ['同盟', '${s.alliances.length}', ''],
      ['宗教 / 文化 / 氏族 / 家族', '${s.religions.length} / ${s.cultures.length} / ${s.clans.length} / ${s.families.length}', ''],
      ['辖区（模组）', '${s.regions.records.length}（含海）', s.regions.map == null ? '无像素图，边界不可用' : '像素级边界已解码'],
    ],
  ));

  // 世界累计统计
  final ms = s.mapStats ?? const <String, dynamic>{};
  final statRows = <List<Object?>>[
    for (final e in _worldStatNames.entries)
      if (ms[e.key] is num) [e.value, Fmt.n(ms[e.key] as num)],
  ];
  if (statRows.isNotEmpty) {
    blocks.add(Heading('世界累计统计（mapStats）'));
    blocks.add(TableBlock(['统计项', '数值'], statRows, note: '来自存档 mapStats 的游戏/模组累计计数，口径为开图以来累计。'));
  }
  final deaths = deathCauses(s);
  if (deaths.isNotEmpty) {
    blocks.add(Heading('死因分布（开图以来累计 ${Fmt.n(deaths.fold<num>(0, (a, b) => a + b.n))} 人）'));
    blocks.add(ChartBar('死因占比', [for (final d in deaths) d.name], [for (final d in deaths) d.share], horizontal: true, valueLabel: '占比'));
    blocks.add(TableBlock(['死因', '人数', '占比'], [
      for (final d in deaths) [d.name, Fmt.n(d.n), Fmt.pct(d.share)],
    ], note: 'deaths_* 的键名中文化；"刀兵" 为武器致死（含战争与斗殴），"寿终" 为自然死亡。'));
  }

  // 世界人口曲线（合并 1/5/10/50/100 年采样表 = 全历史）
  final pop = points(wYearly, 'population_civ');
  if (pop.isNotEmpty) {
    final plague = points(wYearly, 'deaths_plague');
    blocks.add(ChartLine('世界人口与疫死（开图至今；近年逐年、远年按 5/10/50 年采样）', [
      LineSeries('人口', pop),
      if (plague.isNotEmpty) LineSeries('疫死（当年）', plague, dash: true),
    ], yLabel: '人'));
  }

  // 国家排行 + TOP7 人口曲线
  final ranked = s.kingdoms.map((k) => (k, s.kingdomPop(k['id'] as int))).toList()..sort((a, b) => b.$2.compareTo(a.$2));
  blocks.add(TableBlock(
    ['排名', '国家', '人口', '占比', '城市', '国王', '同盟', '宗教', '文化', '建国年'],
    [
      for (var i = 0; i < ranked.length; i++)
        [
          '${i + 1}',
          ranked[i].$1['name'],
          Fmt.n(ranked[i].$2),
          Fmt.pct(s.population == 0 ? null : ranked[i].$2 / s.population),
          '${ranked[i].$1['id'] is int ? s.cities.where((c) => c['kingdomID'] == ranked[i].$1['id']).length : 0}',
          ranked[i].$1['kingID'] is int ? s.personName(ranked[i].$1['kingID'] as int) : '—',
          allianceName[ranked[i].$1['allianceID']] ?? '—',
          s.religionName(ranked[i].$1['id_religion'] as int?) ?? '—',
          s.cultureName(ranked[i].$1['id_culture'] as int?) ?? '—',
          '${Fmt.ModYears((ranked[i].$1['created_time'] as num?) ?? 0)}',
        ],
    ],
    note: '人口按现存人物计；"建国年" = 国家的建立时间。',
  ));
  final top = ranked.take(7).where((e) => e.$2 > 0).toList();
  final series = <LineSeries>[];
  for (final (k, _) in top) {
    final p = points(kingdomYearly(s, k['id'] as int, ['population']), 'population');
    if (p.length > 1) series.add(LineSeries(k['name'] as String, p));
  }
  if (series.isNotEmpty) blocks.add(ChartLine('七大国家人口曲线（存续期间，按采样精度合并）', series, yLabel: '人'));

  // 宗教/文化分布
  final rel = s.populationByActorField('religion');
  final cul = s.populationByActorField('culture');
  blocks.add(ChartPie('宗教分布（现存人口）', [
    for (final e in rel.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) PieSlice(s.religionName(e.key) ?? '无/未知(${e.key})', e.value.toDouble()),
  ]));
  blocks.add(ChartPie('文化分布（现存人口）', [
    for (final e in cul.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) PieSlice(s.cultureName(e.key) ?? '无/未知(${e.key})', e.value.toDouble()),
  ]));
  blocks.add(MapBlock('世界地图：辖区（模组按地形划分）与城市', kind: 'regions', width: s.regions.map?.width ?? 120, height: s.regions.map?.height ?? 104, note: s.regions.map == null ? '无像素图' : '点 = 城市（大小 = 人口）；下方为南'));
  return Chapter('一、世界总览', blocks, anchor: 'overview');
}

// ───────────────────────── 第二部分 政治 ─────────────────────────
Chapter politicsChapter(WorldSnapshot s, {bool full = false}) {
  final blocks = <Block>[];
  final allianceName = {for (final a in s.alliances) a['id'] as int: a['name'] as String? ?? '同盟'};
  final allianceMembers = <int, List<String>>{};
  for (final k in s.kingdoms) {
    final a = k['allianceID'];
    if (a is int) allianceMembers.putIfAbsent(a, () => []).add(k['name'] as String);
  }
  blocks.add(Heading('现行君主与政体'));
  blocks.add(TableBlock(
    ['国家', '政体', '现任君主', '在位自', '年号', '首都', '人口', '同盟', '声望', '王位空悬'],
    [
      for (final k in s.kingdoms.toList()..sort((a, b) => s.kingdomPop(b['id'] as int).compareTo(s.kingdomPop(a['id'] as int))))
        [
          k['name'],
          Zh.gov(Mod.modValue(k, Mod.kingdomGov)?.toString() ?? k['gov']?.toString() ?? k['government']?.toString()),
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
    note: '"政体" 取模组记录的政体；"在位自" 用国王的出现年份近似；"王位空悬" = 存档中无国王（如摄政/空位期）。',
  ));
  blocks.add(Heading('同盟'));
  blocks.add(TableBlock(['同盟', '建于', '成员'], [
    for (final a in s.alliances)
      [a['name'] ?? '?', '${Fmt.ModYears((a['created_time'] as num?) ?? 0)}', allianceMembers[a['id']]?.join('、') ?? '（存档未记录成员）'],
  ], note: '同盟记录本身不带成员表，成员按各国的同盟归属反查。'));

  blocks.add(Heading('君主更替史（模组记录，按人口前 6 国）'));
  final top = s.kingdoms.map((k) => (k, s.kingdomPop(k['id'] as int))).toList()..sort((a, b) => b.$2.compareTo(a.$2));
  for (final (k, _) in top.take(6)) {
    final reigns = Mod.reigns(k);
    if (reigns.isEmpty) continue;
    blocks.add(Paragraph('**${k['name']}**（现任年号：${Mod.eraName(k) ?? "—"}）'));
    blocks.add(TableBlock(['序', '君主', '在位', '政体', '年号', '结局', '谥号/庙号', '功过分', '终年'], [
      for (final r in reigns.take(40))
        [
          '${r['n'] ?? ''}',
          '${r['name'] ?? ''}${r['cn'] != null ? '（${r['cn']}）' : ''}',
          Fmt.years(r['t0'] as num?, r['t1'] as num?),
          Zh.gov(r['gov']?.toString()),
          '${r['era'] ?? ''}',
          Zh.fate(r['fate'] as String?),
          '${r['tpl'] ?? ''}${r['post'] ?? ''}',
          '${r['merit'] ?? ''}',
          '${r['age'] ?? ''}',
        ],
    ]));
  }
  blocks.add(Callout('字段含义（模组）：在位起止年；年号；结局（善终/退位/战死/被废）；谥号与庙号；功过分为模组评分；终年为去世年龄。', kind: 'note'));

  // 历代统治者（原版字段 past_rulers，所有国家）
  final withRulers = s.kingdoms.where((k) => (k['past_rulers'] as List?)?.isNotEmpty == true).toList()
    ..sort((a, b) => s.kingdomPop(b['id'] as int).compareTo(s.kingdomPop(a['id'] as int)));
  if (withRulers.isNotEmpty) {
    blocks.add(Heading('历代统治者（原版 past_rulers，所有国家；已故者属性不保存）'));
    var shown = 0;
    for (final k in withRulers) {
      final pr = (k['past_rulers'] as List).whereType<Map>().toList();
      final rows = <List<Object?>>[
        for (final r in pr)
          () {
            final a = s.actorsById[r['id']];
            final st = a?['custom_data_float'];
            num? v(String key) => st is Map && st[key] is num ? st[key] as num : null;
            return <Object?>[
              r['name'] ?? '?',
              Fmt.years((r['timestamp_ago'] as num?) ?? 0, r['timestamp_end'] as num?),
              Zh.stat(v('warfare')),
              Zh.stat(v('intelligence')),
              Zh.stat(v('diplomacy')),
              Zh.stat(v('stewardship')),
              traitsZh(a?['saved_traits']),
              a == null ? '已故（属性未保存）' : '在世',
            ];
          }(),
      ];
      if (!full && shown >= 200) {
        blocks.add(Paragraph('**${k['name']}**：另有 ${rows.length} 位，已省略（--full 可看全部）。'));
        continue;
      }
      shown += rows.length;
      blocks.add(Paragraph('**${k['name']}**（历任 ${Fmt.n(k['total_kings'])} 位，存档保留 ${pr.length} 条）'));
      blocks.add(TableBlock(['名字', '在位', '军', '智', '外', '治', '特质', '状态'], rows));
    }
    blocks.add(Callout('重要口径：死者的属性存档不保存，已故国王只有名字与起止时间，四维与特质为 —；要补全已故者属性只能靠更早期存档。', kind: 'note'));
  }

  // 已灭亡国家（统计库 KingdomData）
  if (s.deadKingdoms.isNotEmpty) {
    final dead = s.deadKingdoms.toList()..sort((a, b) => ((b['died_time'] as num?) ?? 0).compareTo((a['died_time'] as num?) ?? 0));
    final rowsDead = <List<Object?>>[
      for (final r in dead)
        [
          r['name'],
          '${Fmt.ModYears((r['created_time'] as num?) ?? 0)}',
          '${Fmt.ModYears((r['died_time'] as num?) ?? 0)}',
          '${(((r['died_time'] as num?) ?? 0) - ((r['created_time'] as num?) ?? 0)).abs() < 1e-6 ? 0 : (((r['died_time'] as num) - (r['created_time'] as num)) / 60).toStringAsFixed(1)}',
          Fmt.n(r['total_kills']),
          Fmt.n(r['total_deaths']),
          Fmt.n(r['total_births']),
          Fmt.n(r['renown']),
          r['kingID'] == null || (r['kingID'] is int && (r['kingID'] as int) < 0) ? '—' : s.personName(r['kingID'] as int),
        ],
    ];
    final showDead = full ? rowsDead : rowsDead.take(60).toList();
    blocks.add(Heading('已灭亡国家（统计库 KingdomData，按灭亡时间倒序${full ? '' : '，前 60'}，共 ${rowsDead.length}）'));
    blocks.add(TableBlock(['国家', '建国年', '灭亡年', '寿命(年)', '杀', '死', '生', '声望', '末代国王'], showDead,
        note: 'KingdomData 只保留已不在地图上的国家；"寿命" = 灭亡年 − 建国年；末代国王为 id 指向的人物名，死者只留名字或为 —。'));
  }

  blocks.add(Heading('国家账本（模组记录，按时间正序，近 40 条）'));
  final ledgerRows = <List<Object?>>[];
  for (final (k, _) in top.take(6)) {
    for (final e in Mod.ledger(k).take(20)) {
      final target = e.target.isEmpty ? '' : (Zh.policy(e.target) ?? e.target);
      ledgerRows.add([e.year, k['name'], Zh.ledger(e.type), target, e.amount]);
    }
  }
  ledgerRows.sort((a, b) => (a[0] as int).compareTo(b[0] as int));
  final recent = ledgerRows.length <= 40 ? ledgerRows : ledgerRows.sublist(ledgerRows.length - 40);
  blocks.add(TableBlock(['年', '国家', '事项', '对象', '金额'], recent, note: '金额为模组内部计分，正为收入、负为支出；对象中"税制·N"等为政策编号。'));
  return Chapter('二、政治', blocks, anchor: 'politics');
}

// ───────────────────────── 第四部分 战争 ─────────────────────────
Chapter warsChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final ongoing = s.ongoingWars();
  blocks.add(Heading('进行中的战争（未记录结束时间）'));
  blocks.add(TableBlock(['开战', '战争', '类型', '攻方', '守方', '持续', '累计死亡'], [
    for (final w in ongoing.take(40))
      [
        Fmt.date((w['created_time'] as num?) ?? 0),
        w['name'] ?? '?',
        Zh.warType(w['war_type'] as String?),
        s.warSide(w, 'list_attackers').join('、'),
        s.warSide(w, 'list_defenders').join('、'),
        '至今 ${s.warYears(w)} 年',
        Fmt.n(w['total_deaths']),
      ],
  ], note: '"累计死亡" 为存档字段；已亡国参战方仍会列出，含一方已亡的"僵尸战争"。'));

  // 全部战争：按开战时间正序，附持续时间
  final all = s.wars.toList()..sort((a, b) => ((a['created_time'] as num?) ?? 0).compareTo((b['created_time'] as num?) ?? 0));
  blocks.add(Heading('历代战争一览（按开战时间正序）'));
  blocks.add(TableBlock(['开战', '结束', '持续', '战争', '类型', '攻方', '守方', '累计死亡'], [
    for (final w in all)
      [
        Fmt.date((w['created_time'] as num?) ?? 0),
        WorldSnapshot.warEnd(w) == null ? '进行中' : Fmt.date(WorldSnapshot.warEnd(w)!),
        '${s.warYears(w)} 年',
        w['name'] ?? '?',
        Zh.warType(w['war_type'] as String?),
        s.warSide(w, 'list_attackers').join('、'),
        s.warSide(w, 'list_defenders').join('、'),
        Fmt.n(w['total_deaths']),
      ],
  ], note: '持续年数 = 结束年 − 开战年（进行中算到存档年份）；未参战方变更不另计。'));

  final big = all.where((w) => ((w['total_deaths'] as num?) ?? 0) > 0).toList()..sort((a, b) => ((b['total_deaths'] as num?) ?? 0).compareTo((a['total_deaths'] as num?) ?? 0));
  final big12 = big.take(12).toList();
  if (big12.isNotEmpty) {
    blocks.add(ChartBar('历代大战（按累计死亡，前 12）', [for (final w in big12) '${Fmt.ModYears((w['created_time'] as num?) ?? 0)}年 ${w['name']}'], [for (final w in big12) ((w['total_deaths'] as num?) ?? 0).toDouble()], horizontal: true, valueLabel: '死亡'));
  }
  // 战争死亡（合并各采样表，按年合计）
  final byYear = <int, double>{};
  for (final w in s.wars) {
    final id = w['id'];
    if (id is! int) continue;
    for (final r in s.stats.mergedSeries('War', id: id, columns: const ['deaths'])) {
      final d = r['deaths'];
      if (d is num) byYear[(r['year'] as num).round()] = (byYear[(r['year'] as num).round()] ?? 0) + d.toDouble();
    }
  }
  final pts = [for (final e in byYear.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) (x: e.key.toDouble(), y: e.value)];
  if (pts.length > 1) blocks.add(ChartLine('战争死亡（按年合计，合并各采样精度）', [LineSeries('死亡', pts)], yLabel: '人'));
  blocks.add(MapBlock('地图：各国现存地盘（按城市归属着色）', kind: 'kingdoms', width: s.regions.map?.width ?? 120, height: s.regions.map?.height ?? 104, note: '每格按最近城市的国家着色，仅供看势力范围'));
  return Chapter('四、战争', blocks, anchor: 'wars');
}

// ───────────────────────── 第五部分 地理与辖区 ─────────────────────────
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
    final eco = Mod.ecoMix(c).entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final ex = Mod.exonyms(c).values.toSet().join('/');
    cityRows.add([
      c['name'],
      p == null ? '—' : '(${p.x.round()},${p.y.round()})',
      Fmt.n(s.cityPop(c['id'] as int)),
      s.kingdomName(c['kingdomID'] as int?),
      c['leaderID'] == null ? '—' : s.personName(c['leaderID'] as int),
      reg == null ? '—' : (reg.isSea ? '海' : '${reg.ordinal}'),
      '${f.year ?? '—'}',
      f.mother ?? '独立建城',
      Zh.eco(eco.take(2)),
      '${Mod.firstTradeYear(c) ?? '—'}',
      ex.isEmpty ? '—' : ex,
    ]);
  }
  blocks.add(TableBlock(['城市', '坐标(格)', '人口', '国家', '领主', '辖区', '建城年', '母城(殖民来源)', '生态', '首次外记', '他文化称呼'], cityRows,
      note: '"母城" 来自模组记录（谁派的移民建城），保留英文的为模组早期记录的原名；"首次外记" = 首次与他文化贸易/被记载的年份。坐标下方为南。'));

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
    final sorted = ecoAgg.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    blocks.add(ChartBar('城市生态构成（人口加权）', [for (final e in sorted) Zh.token(e.key)], [for (final e in sorted) e.value / ecoTotal], valueLabel: '占比'));
  }
  return Chapter('五、地理与辖区', blocks, anchor: 'regions');
}

// ───────────────────────── 第六部分 瘟疫与健康 ─────────────────────────
Chapter healthChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final wy = worldYearly(s);
  final plague = points(wy, 'deaths_plague');
  final infected = points(wy, 'infected');
  blocks.add(ChartLine('世界疫死与感染（开图至今）', [
    if (plague.isNotEmpty) LineSeries('疫死（当年）', plague),
    if (infected.isNotEmpty) LineSeries('感染人数', infected, dash: true),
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
  final cityPlagueList = <(String, int)>[];
  final cityByName = {for (final c in s.cities) c['name'] as String: c};
  for (final c in s.cities) {
    final rows = cityYearly(s, c['id'] as int, ['deaths_plague']);
    final sum = rows.fold(0, (a, r) => a + (((r['deaths_plague'] as num?) ?? 0).toInt()));
    if (sum > 0) cityPlagueList.add((c['name'] as String, sum));
  }
  cityPlagueList.sort((a, b) => b.$2.compareTo(a.$2));
  if (cityPlagueList.isNotEmpty) {
    blocks.add(ChartBar('城市疫死累计（前 15）', [for (final e in cityPlagueList.take(15)) e.$1], [for (final e in cityPlagueList.take(15)) e.$2.toDouble()], horizontal: true, valueLabel: '人'));
    final topCity = cityPlagueList.first;
    final rows = cityYearly(s, (cityByName[topCity.$1]?['id'] ?? s.cities.first['id']) as int, ['deaths_plague', 'population']);
    blocks.add(ChartLine('重灾区 ${topCity.$1}：人口与疫死', [
      LineSeries('人口', points(rows, 'population')),
      LineSeries('疫死', points(rows, 'deaths_plague'), dash: true),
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
  if (kd.isNotEmpty) blocks.add(TableBlock(['国家', '疫死累计（存续期间）'], [for (final e in kd.take(12)) [e.$1, '${e.$2}']], note: '已灭亡国家的疫死不在年度表中（表只含现存国家）。'));
  blocks.add(Callout('疫死口径：当年死于瘟疫的人数；感染人数见"感染"列。统计库只对现存实体保留序列，亡国的损失只能从事件日志推断。', kind: 'note'));
  return Chapter('六、瘟疫与健康', blocks, anchor: 'health');
}

// ───────────────────────── 第七部分 历史 ─────────────────────────
Chapter historyChapter(WorldSnapshot s) {
  final blocks = <Block>[];
  final ev = s.stats.logEvents(limit: 2000);
  if (ev.isEmpty) {
    blocks.add(Callout('统计库无事件日志（旧版存档）。', kind: 'warn'));
    return Chapter('七、历史年表', blocks, anchor: 'history');
  }
  final counts = <String, int>{};
  for (final e in ev) {
    counts[e.assetId] = (counts[e.assetId] ?? 0) + 1;
  }
  final cs = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  blocks.add(Paragraph('事件日志共 ${ev.length} 条（统计库最多保留最近 2000 条），时间范围 ${ev.last.year.round()}–${ev.first.year.round()} 年。'));
  blocks.add(ChartBar('事件类型分布（前 15）', [for (final e in cs.take(15)) Zh.event(e.key)], [for (final e in cs.take(15)) e.value.toDouble()], horizontal: true, valueLabel: '条'));
  const important = {
    'kingdom_destroyed': '国家灭亡',
    'kingdom_new': '新国家建立',
    'king_new': '新君即位',
    'king_killed': '君主被杀',
    'king_dead': '君主去世',
    'city_new': '新城建立',
    'city_destroyed': '城市毁灭',
    'diplomacy_war_started': '战争爆发',
    'diplomacy_war_ended': '战争结束',
    'alliance_new': '同盟成立',
    'alliance_dissolved': '同盟解散',
    'kingdom_shattered': '国家崩溃',
  };
  final picked = ev.where((e) => important.containsKey(e.assetId)).toList()
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp)); // 正序：从早到晚
  // 大事密度：每 25 年一段
  final dens = <int, int>{};
  for (final e in picked) {
    final b = (e.year / 25).floor() * 25;
    dens[b] = (dens[b] ?? 0) + 1;
  }
  final densKeys = dens.keys.toList()..sort();
  if (densKeys.length > 1) {
    blocks.add(ChartBar('大事密度（每 25 年的重大事件数）', [for (final k in densKeys) '$k–${k + 24}'], [for (final k in densKeys) dens[k]!.toDouble()], valueLabel: '件'));
  }
  blocks.add(Heading('大事记（灭亡/建国/新君/新城/战争，按时间正序）'));
  blocks.add(TableBlock(['时间', '事件', '对象', '补充'], [
    for (final e in picked.take(300))
      [Fmt.date(e.timestamp), important[e.assetId] ?? Zh.event(e.assetId), e.special1 ?? '', [e.special2, e.special3].whereType<String>().join(' / ')],
  ], note: '时间为存档 tick 换算的近似月份（60 tick = 1 年，5 tick ≈ 1 月）；统计库只保留最近 2000 条日志，更早历史需解码 chronicle.dat。'));
  // 亡国名录
  final destroyed = ev.where((e) => e.assetId == 'kingdom_destroyed').toList()..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  if (destroyed.isNotEmpty) {
    blocks.add(Heading('日志期内的亡国（按时间正序）'));
    blocks.add(TableBlock(['时间', '国家'], [for (final e in destroyed) [Fmt.date(e.timestamp), e.special1 ?? '']]));
  }
  return Chapter('七、历史年表', blocks, anchor: 'history');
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
      ['存档名', s.bundle.label],
    ]),
    Heading('口径说明'),
    const Paragraph(
        '- 年份：60 tick = 1 年；存档年份取人物最新出现时间。\n'
        '- 坐标：格（8 像素 = 1 格），x 向东，**y 小为南**（与游戏画面一致）。\n'
        '- 辖区边界：来自模组 `vd_region3_tiles` 像素图（1 字节头 + raw-deflate + varint 行程编码）；值 1 为海。\n'
        '- "进行中战争" = 未记录结束时间，含一方已亡的僵尸战争。\n'
        '- 历史曲线：统计库按"越近越细"分表（近年逐年、远年 5/10/50/100 年一采），报告已合并为一条全历史曲线；粗采样点的"当年"数值是模组/游戏的区间累计口径。\n'
        '- 统计库序列只含现存实体；亡国数据只能从事件日志推断。\n'
        '- 多个存档：按导出时间聚类配对，同一簇里有多份存档时再按文件夹或"地图年份 ↔ 统计库最后年份"配对；同名存档自动编号。'),
    ...selfCheckBlocks(s),
    Heading('解析告警'),
    Callout((g['warnings'] as List).isEmpty ? '无告警。' : (g['warnings'] as List).join('\n'), kind: 'warn'),
    Heading('未知/推测字段（不作为结论）'),
    const Paragraph('- 辖区表 f11（指标 250–350）、f19、f12–f14 三组计数器：语义未确认，报告不展示。\n- 天气类型号：模组未存图例。\n- chronicle.dat（CHRN v4）：仅解析头部，主体结构未破译。'),
  ], anchor: 'appendix');
}
