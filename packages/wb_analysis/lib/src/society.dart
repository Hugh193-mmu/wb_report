import 'package:wb_decoder/wb_decoder.dart';
import 'package:wb_model/wb_model.dart';

import 'blocks.dart';
import 'zh.dart';

// ───────────────────────── 家族与人种 ─────────────────────────
// 口径参考同类工具的做法（DeepSeek Harness《WorldBox 存档提取器》），
// 适配到本报告的块结构；只统计 asset_id == human 的纯人类单位。
Chapter societyChapter(WorldSnapshot s, {bool full = false}) {
  final blocks = <Block>[];

  // 氏族
  if (s.clans.isNotEmpty) {
    final clanMember = <int, int>{};
    for (final a in s.actorsById.values) {
      final c = a['clan'];
      if (c is int) clanMember[c] = (clanMember[c] ?? 0) + 1;
    }
    final clans = s.clans.toList()..sort((a, b) => ((b['renown'] as num?) ?? 0).compareTo((a['renown'] as num?) ?? 0));
    final show = full ? clans : clans.take(40).toList();
    blocks.add(Heading('氏族（按声望排序${full ? '，全部' : '，前 40'}，共 ${clans.length} 个）'));
    blocks.add(TableBlock(
      ['氏族', '创立者', '创立城', '所属国', '创立年', '声望', '现任族长', '累计生育', '历任族长（前 4）', '成员数'],
      [
        for (final c in show)
          [
            c['name'],
            c['founder_actor_name'] ?? '—',
            c['founder_city_name'] ?? '—',
            s.kingdomName(c['founder_kingdom_id'] as int?),
            '${Fmt.ModYears((c['created_time'] as num?) ?? 0)}',
            Fmt.n(c['renown']),
            c['chief_id'] == null ? '—' : s.personName(c['chief_id'] as int),
            Fmt.n(c['total_births']),
            _names(c['past_chiefs']),
            '${clanMember[c['id']] ?? 0}',
          ],
      ],
      note: '"成员数" 按现存人物的氏族归属统计；"所属国" 若标"已灭亡"取自统计库 KingdomData；已故族长只剩名字与起止年。',
    ));
  } else {
    blocks.add(Callout('存档没有氏族（clans）记录。', kind: 'note'));
  }

  // 人种
  if (s.subspecies.isNotEmpty) {
    final living = <int, int>{};
    for (final h in s.humans) {
      final v = h['subspecies'];
      if (v is int) living[v] = (living[v] ?? 0) + 1;
    }
    final subs = s.subspecies.toList()..sort((a, b) => (living[b['id']] ?? 0).compareTo(living[a['id']] ?? 0));
    // 只展示还有人类成员的亚种，动物亚种不计
    final subsHuman = subs.where((r) => (living[r['id']] ?? 0) > 0).toList();
    blocks.add(Heading('人种（subspecies，按现存人类数排序，${subsHuman.length} 个有人类成员 / 共 ${subs.length} 个亚种）'));
    blocks.add(TableBlock(
      ['人种', '物种', '诞生年', '现存人类', '占人类比', '肤色', '生态', '特质（前 4）'],
      [
        for (final r in subsHuman)
          [
            r['name'],
            Zh.species(r['species_id']),
            '${Fmt.ModYears((r['created_time'] as num?) ?? 0)}',
            Fmt.n(living[r['id']] ?? 0),
            Fmt.pct(s.humans.isEmpty ? null : living[r['id']]! / s.humans.length),
            '${r['skin_id'] ?? '—'}',
            Zh.token(r['biome_variant']?.toString() ?? ''),
            _traits(r['saved_traits']),
          ],
      ],
      note: '"现存人类" 按人物的 subspecies 归属统计（含无国籍者）；动物亚种记录不展示；亚种记录本身不含出生/死亡累计。',
    ));
    final top = subsHuman.take(8).toList();
    if (top.length > 1) {
      final rest = s.humans.where((h) => h['subspecies'] is int).length - top.fold<int>(0, (a, r) => a + (living[r['id']] ?? 0));
      blocks.add(ChartPie('现存人类的人种构成（前 8）', [
        for (final r in top) PieSlice('${r['name']}', (living[r['id']] ?? 0).toDouble()),
        if (rest > 0) PieSlice('其他人种', rest.toDouble()),
      ]));
    }
  } else {
    blocks.add(Callout('存档没有人种（subspecies）记录。', kind: 'note'));
  }

  // 名人档案
  final picks = <int, Set<String>>{};
  void add(int? id, String why) {
    if (id != null && s.humansById[id] != null) picks.putIfAbsent(id, () => {}).add(why);
  }

  for (final k in s.kingdoms) {
    add(k['kingID'] as int?, '国王');
  }
  for (final c in s.cities) {
    add(c['leaderID'] as int?, '城主');
  }
  for (final ar in s.armies) {
    add(ar['id_captain'] as int?, '军队队长');
  }
  final byExp = s.humans.toList()..sort((a, b) => ((b['experience'] as num?) ?? 0).compareTo((a['experience'] as num?) ?? 0));
  for (final a in byExp.take(15)) {
    add(a['id'] as int?, '高经验');
  }
  if (picks.isNotEmpty) {
    final list = picks.entries.map((e) => (s.humansById[e.key]!, e.value)).toList()
      ..sort((a, b) => ((b.$1['experience'] as num?) ?? 0).compareTo((a.$1['experience'] as num?) ?? 0));
    final show = full ? list : list.take(60).toList();
    blocks.add(Heading('名人档案（国王 / 城主 / 军队队长 / 高经验者${full ? '' : '，按经验取前 60，共 ${list.length} 人'}）'));
    blocks.add(TableBlock(
      ['名字', '身份', '国家', '城市', '职业', '军', '智', '外', '治', '经验', '健康', '世代', '性别', '特质（前 6）'],
      [
        for (final (a, why) in show)
          [
            s.personName(a['id'] as int),
            why.toList().join('/'),
            s.kingdomName(a['civ_kingdom_id'] as int?),
            a['cityID'] == null ? '—' : s.cityName(a['cityID'] as int),
            Zh.profession(a['profession']),
            Zh.stat(_st(a, 'warfare')),
            Zh.stat(_st(a, 'intelligence')),
            Zh.stat(_st(a, 'diplomacy')),
            Zh.stat(_st(a, 'stewardship')),
            Fmt.n(a['experience']),
            Fmt.n(a['health']),
            '${a['generation'] ?? '—'}',
            a['sex'] == 1 ? '男' : '女',
            _traits(a['saved_traits'], 6),
          ],
      ],
      note: '四维（军/智/外/治）来自人物 custom_data_float，缺失为 —；"性别"按自检口径：sex==1 为男，其余（0 或缺失）为女。死者属性不保存，已故名人不在此表。',
    ));
  } else {
    blocks.add(Callout('没有可展示的人物（无人类单位或无国籍归属）。', kind: 'note'));
  }
  return Chapter('三、家族与人种', blocks, anchor: 'society');
}

/// 特质列表 → 中文化（前 n 个）。
String _traits(Object? raw, [int n = 4]) {
  if (raw is! List || raw.isEmpty) return '—';
  final parts = raw.whereType<String>().take(n).map(Zh.token).toList();
  final more = raw.length > n ? '…' : '';
  return parts.isEmpty ? '—' : '${parts.join('、')}$more';
}

/// 历任族长名字（前 4）。
String _names(Object? raw) {
  if (raw is! List || raw.isEmpty) return '—';
  final parts = raw.whereType<Map>().map((m) => '${m['name'] ?? ''}').where((s) => s.isNotEmpty).take(4).toList();
  return parts.isEmpty ? '—' : parts.join('、');
}

num? _st(Map a, String key) {
  final m = a['custom_data_float'];
  if (m is Map && m[key] is num) return m[key] as num;
  return null;
}

// ───────────────────────── 附录：数据自检与口径 ─────────────────────────
/// 用数据自动核对口径：sex 编码、父母槽位、姓氏/家族/文化/宗教/语言/人种的继承方向。
List<Block> selfCheckBlocks(WorldSnapshot s) {
  final A = s.humansById;
  if (A.isEmpty) return [const Callout('无人类单位，无法做数据自检。', kind: 'note')];
  final sexAll = <int?, int>{};
  for (final a in A.values) {
    sexAll[a['sex'] is int ? a['sex'] as int : null] = (sexAll[a['sex'] is int ? a['sex'] as int : null] ?? 0) + 1;
  }
  final p1 = <int?, int>{}, p2 = <int?, int>{};
  var both = 0, sameF = 0, sameM = 0;
  var famF = 0, famM = 0, famN = 0;
  const labels = {'culture': '文化', 'religion': '宗教', 'language': '语言', 'subspecies': '人种'};
  final dir = <String, (int, int)>{for (final k in labels.keys) k: (0, 0)};
  String? sur(Map? a) {
    final m = a?['custom_data_string'];
    if (m is! Map) return null;
    final v = m[Mod.surname] ?? m['chinese_family_name'];
    return v is String && v.isNotEmpty ? v : null;
  }

  for (final a in A.values) {
    final f = A[a['parent_id_1']];
    final m = A[a['parent_id_2']];
    if (f != null) p1[f['sex'] is int ? f['sex'] as int : null] = (p1[f['sex'] is int ? f['sex'] as int : null] ?? 0) + 1;
    if (m != null) p2[m['sex'] is int ? m['sex'] as int : null] = (p2[m['sex'] is int ? m['sex'] as int : null] ?? 0) + 1;
    if (f == null || m == null) continue;
    final n = sur(a);
    if (n != null) {
      both++;
      if (n == sur(f)) sameF++;
      if (n == sur(m)) sameM++;
    }
    final fam = a['family'];
    if (fam == null) {
      famN++;
    } else {
      if (fam == f['family']) famF++;
      if (fam == m['family']) famM++;
    }
    for (final k in dir.keys) {
      if (a[k] != null && a[k] == f[k]) dir[k] = (dir[k]!.$1 + 1, dir[k]!.$2);
      if (a[k] != null && a[k] == m[k]) dir[k] = (dir[k]!.$1, dir[k]!.$2 + 1);
    }
  }
  String pct(int n, int d) => d == 0 ? '—' : Fmt.pct(n / d);
  final rows = <List<Object?>>[
    ['全体人类 sex 分布', sexAll.entries.map((e) => '${e.key ?? '缺失'}: ${e.value}').join('，')],
    ['parent_id_1（父亲槽位）性别分布', p1.entries.map((e) => '${e.key ?? '缺失'}: ${e.value}').join('，')],
    ['parent_id_2（母亲槽位）性别分布', p2.entries.map((e) => '${e.key ?? '缺失'}: ${e.value}').join('，')],
    ['姓氏继承（${Mod.surname} / chinese_family_name）', '样本 $both 例：随父 $sameF（${pct(sameF, both)}）、随母 $sameM（${pct(sameM, both)}）'],
    ['家族（family）继承', '随父 $famF、随母 $famM、无家族 $famN'],
    for (final e in dir.entries) ['${labels[e.key]}继承（父母均在档的子女）', '随父 ${e.value.$1}、随母 ${e.value.$2}'],
  ];
  final inferredSex = (p1[1] ?? 0) > (p1[0] ?? 0) && (p1[1] ?? 0) > (p1[null] ?? 0) ? '父槽位多为 sex=1' : '父槽位并非以 sex=1 为主，请人工复核';
  return [
    const Heading('数据自检与口径'),
    TableBlock(['检查项', '结果'], rows, note: '继承统计只计父母双方都在存档里的子女；"随父/随母" 指子女的该字段与父亲 / 母亲相同（可同时相同）。'),
    Paragraph('由 parent_id_1 性别分布可核对本报告的编码假设 **sex = 1 为男，0 或缺失为女**：$inferredSex。'
        '姓氏继承方向若接近 100% 随母或随父，说明该存档的模组（chinesename）设定如此，报告中的姓氏口径以此为准。'),
    const Callout('说明：结论只对本存档有效；换模组/版本后编码可能变化，本节每次生成都会重新计算。', kind: 'note'),
  ];
}
