import 'package:wb_decoder/wb_decoder.dart';

/// 一个存档的统一快照：地图 JSON + meta + 辖区 + 统计库，以及常用索引。
/// 只做"索引与访问"，不做解读（解读在 wb_analysis）。
class WorldSnapshot {
  WorldSnapshot({
    required this.bundle,
    required this.world,
    required this.year,
    required this.regions,
    required this.stats,
    required this.guard,
    this.meta,
    this.chronicle,
  }) {
    _index();
  }

  final SaveBundle bundle;
  final Map<String, dynamic> world;
  final Map<String, dynamic>? meta;
  final int year;
  final RegionData regions;
  final StatsDb stats;
  final SchemaGuard guard;
  final ChronicleHeader? chronicle;

  late final Map<int, Map<String, dynamic>> actorsById;
  late final Map<int, Map<String, dynamic>> citiesById;
  late final Map<int, String> kingdomNames;
  late final Map<int, int> kingdomPopulation; // 现存人口
  late final Map<int, int> cityPopulation;
  late final List<Map<String, dynamic>> cities;
  late final List<Map<String, dynamic>> kingdoms;
  late final List<Map<String, dynamic>> wars;
  late final List<Map<String, dynamic>> alliances;
  late final List<Map<String, dynamic>> religions;
  late final List<Map<String, dynamic>> cultures;
  late final List<Map<String, dynamic>> clans;
  late final List<Map<String, dynamic>> families;
  late final List<Map<String, dynamic>> subspecies;
  late final List<Map<String, dynamic>> languages;
  late final List<Map<String, dynamic>> armies;
  late final List<Map<String, dynamic>> deadKingdoms; // 统计库 KingdomData 里已不在地图上的国家
  late final List<Map<String, dynamic>> humans; // 纯人类单位（asset_id == human / *_human）
  late final Map<int, Map<String, dynamic>> humansById;
  late final int population;

  /// 世界累计统计（mapStats）：建国/灭国/战争/死因等。meta 与地图 JSON 里都可能有，优先 meta。
  Map<String, dynamic>? get mapStats {
    final a = meta?['mapStats'];
    if (a is Map) return Map<String, dynamic>.from(a);
    final b = world['mapStats'];
    return b is Map ? Map<String, dynamic>.from(b) : null;
  }

  /// 是否旧版（v13/16）结构：没有 actors_data，单位在 actors[].status 里。目前不做完整解析。
  bool get isLegacyLayout => !world.containsKey('actors_data') && world['actors'] is List;

  static bool isHuman(Map a) {
    final s = '${a['asset_id'] ?? a['assetID'] ?? a['statsID'] ?? ''}';
    return s == 'human' || s == 'unit_human' || s.endsWith('_human');
  }

  static WorldSnapshot load(SaveBundle bundle) {
    final guard = SchemaGuard();
    final meta = bundle.metaPath != null ? SaveReader.readJson(bundle.metaPath!) : null;
    guard.inspectMeta(meta);
    final world = SaveReader.readJson(bundle.mapPath);
    guard.inspectWorld(world);
    final regions = RegionData.fromMapJson(world);
    guard.warnings.addAll(regions.warnings);
    final stats = StatsDb.open(bundle.statsPath);
    ChronicleHeader? ch;
    if (bundle.chroniclePath != null) {
      try {
        ch = SaveReader.readChronicle(bundle.chroniclePath!);
      } catch (e) {
        guard.warn('chronicle 解析失败：$e');
      }
    }
    return WorldSnapshot(
      bundle: bundle,
      world: world,
      meta: meta,
      year: SaveBundle.currentYear(world),
      regions: regions,
      stats: stats,
      guard: guard,
      chronicle: ch,
    );
  }

  void _index() {
    List<Map<String, dynamic>> L(String key) {
      final v = world[key];
      if (v is! List) return [];
      return v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    }
    actorsById = {for (final a in L('actors_data')) a['id']: a};
    cities = L('cities');
    citiesById = {for (final c in cities) c['id']: c};
    kingdoms = L('kingdoms');
    kingdomNames = {for (final k in kingdoms) k['id'] as int: k['name'] as String};
    wars = L('wars');
    alliances = L('alliances');
    religions = L('religions');
    cultures = L('cultures');
    clans = L('clans');
    families = L('families');
    subspecies = L('subspecies');
    languages = L('languages');
    armies = L('armies');
    humans = actorsById.values.where(isHuman).toList();
    humansById = {for (final h in humans) h['id'] as int: h};
    deadKingdoms = [
      for (final r in stats.all('KingdomData'))
        if (!kingdomNames.containsKey(r['id'])) Map<String, dynamic>.from(r),
    ];
    cityPopulation = {};
    kingdomPopulation = {};
    for (final a in actorsById.values) {
      final k = a['civ_kingdom_id'];
      final c = a['cityID'];
      if (k is int) kingdomPopulation[k] = (kingdomPopulation[k] ?? 0) + 1;
      if (k is int && c is int) cityPopulation[c] = (cityPopulation[c] ?? 0) + 1;
    }
    population = kingdomPopulation.values.fold(0, (a, b) => a + b);
  }

  // ---- 地名/人名 ----
  String kingdomName(int? id) {
    if (kingdomNames.containsKey(id)) return kingdomNames[id]!;
    for (final d in deadKingdoms) {
      if (d['id'] == id) return '${d['name'] ?? '无名'}（已灭亡）';
    }
    return '未知($id)';
  }

  /// 国家名（不带"已灭亡"后缀），用于表格。
  String kingdomPlainName(int? id) {
    if (kingdomNames.containsKey(id)) return kingdomNames[id]!;
    for (final d in deadKingdoms) {
      if (d['id'] == id) return '${d['name'] ?? '无名'}';
    }
    return '未知($id)';
  }

  String? clanName(int? id) => clans.where((c) => c['id'] == id).firstOrNull?['name'] as String?;
  String? subspeciesName(int? id) => subspecies.where((c) => c['id'] == id).firstOrNull?['name'] as String?;
  String? languageName(int? id) => languages.where((c) => c['id'] == id).firstOrNull?['name'] as String?;
  String cityName(int? id) => citiesById[id]?['name'] as String? ?? '未知($id)';
  String personName(int? id) => Mod.personName(actorsById[id]);
  String? religionName(int? id) {
    for (final r in religions) {
      if (r['id'] == id) return r['name'] as String?;
    }
    return null;
  }
  String? cultureName(int? id) {
    for (final c in cultures) {
      if (c['id'] == id) return c['name'] as String?;
    }
    return null;
  }

  /// 城市中心坐标（格）：zones 的 x/y 均值。
  ({double x, double y})? cityPos(Map city) {
    final zs = city['zones'];
    if (zs is! List || zs.isEmpty) return null;
    var sx = 0.0, sy = 0.0, n = 0;
    for (final z in zs.whereType<Map>()) {
      if (z['x'] is num && z['y'] is num) {
        sx += (z['x'] as num).toDouble();
        sy += (z['y'] as num).toDouble();
        n++;
      }
    }
    if (n == 0) return null;
    return (x: sx / n, y: sy / n);
  }

  /// 城市所属辖区（像素图优先）。
  RegionRecord? cityRegion(Map city) {
    final p = cityPos(city);
    return p == null ? null : regions.regionAt(p.x, p.y);
  }

  /// 城市人口（现存）。
  int cityPop(int id) => cityPopulation[id] ?? 0;

  /// 国家人口（现存）。
  int kingdomPop(int id) => kingdomPopulation[id] ?? 0;

  /// 每个辖区的城市列表。
  Map<int, List<Map<String, dynamic>>> citiesByRegionOrdinal() {
    final out = <int, List<Map<String, dynamic>>>{};
    for (final c in cities) {
      final r = cityRegion(c);
      if (r == null) continue;
      out.putIfAbsent(r.ordinal, () => []).add(c);
    }
    return out;
  }

  /// 文化/宗教人口分布（现存人口口径）。
  Map<int, int> populationByActorField(String field) {
    final out = <int, int>{};
    for (final a in actorsById.values) {
      if (a['civ_kingdom_id'] is! int) continue;
      final v = a[field];
      if (v is int) out[v] = (out[v] ?? 0) + 1;
    }
    return out;
  }

  /// 战争结束时间（部分存档用 `died_time`，部分用 `war_ended_time`）；未记录即进行中。
  static int? warEnd(Map war) {
    final v = war['died_time'] ?? war['war_ended_time'];
    return v is num ? v.toInt() : null;
  }

  /// 战争持续年数（取整，进行中算到存档年份）。
  int warYears(Map war) {
    final t0 = (war['created_time'] as num?) ?? 0;
    final t1 = warEnd(war) ?? year * 60;
    final y = ((t1 - t0) / 60).round();
    return y < 0 ? 0 : y;
  }

  /// 进行中的战争（未记录结束时间）。含已亡国的"僵尸战争"。
  List<Map<String, dynamic>> ongoingWars() => wars.where((w) => warEnd(w) == null).toList()
    ..sort((a, b) => ((b['created_time'] as num?) ?? 0).compareTo((a['created_time'] as num?) ?? 0));

  List<String> warSide(Map war, String key) {
    final v = war[key];
    if (v is! List) return [];
    return v.map((e) => e is int ? kingdomName(e) : '$e').toList();
  }

  /// 年度序列便捷方法。
  List<Map<String, Object?>> yearly(String entity, int id, [List<String>? cols]) {
    final t = stats.yearlyTable(entity);
    return t == null ? [] : stats.series(t, id, cols);
  }

  /// 世界年度序列（最细表）。
  List<Map<String, Object?>> worldYearly([List<String>? cols]) {
    final t = stats.yearlyTable('World');
    if (t == null) return [];
    final rows = stats.all(t, orderBy: 'timestamp');
    return rows;
  }

  void close() => stats.close();
}
