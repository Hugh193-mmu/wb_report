import 'package:sqlite3/sqlite3.dart';

import 'region.dart';

/// 统计库（`map_stats.s3db`）只读访问。
///
/// 表按"实体 + 采样间隔"组织：`KingdomYearly1`（每年）、`KingdomYearly5`（每 5 年）、10/50/100。
/// 其他实体：City / Clan / Culture / Family / Language / Religion / Subspecies / Alliance / Army / War / World。
/// 另有 `KingdomData`（国家静态汇总）与 `WorldLogMessage`（最近 2000 条事件日志）。
class StatsDb {
  StatsDb._(this._db, this.path, this.tables);

  final Database _db;
  final String path;
  final Set<String> tables;

  static const intervals = [1, 5, 10, 50, 100, 500, 1000, 5000, 10000];

  static StatsDb open(String path) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    final names = <String>{};
    for (final row in db.select("select name from sqlite_master where type='table'")) {
      names.add(row['name'] as String);
    }
    return StatsDb._(db, path, names);
  }

  void close() => _db.dispose();

  /// 选择某实体的最细年度表（优先 1 年，其次 5、10…）。无则返回 null。
  String? yearlyTable(String entity) {
    for (final i in intervals) {
      final t = '${entity}Yearly$i';
      if (!tables.contains(t)) continue;
      final n = _selectOne("select count(*) from '$t'");
      if (n is int && n > 0) return t;
    }
    return null;
  }

  List<String> get entityKinds {
    final out = <String>{};
    final reg = RegExp(r'^(.+)Yearly\d+$');
    for (final t in tables) {
      final m = reg.firstMatch(t);
      if (m != null) out.add(m.group(1)!);
    }
    return out.toList()..sort();
  }

  List<String> columnsOf(String table) {
    final cols = <String>[];
    for (final r in _db.select('pragma table_info("$table")')) {
      cols.add(r['name'] as String);
    }
    return cols;
  }

  Object? _selectOne(String sql) {
    final rows = _db.select(sql);
    if (rows.isEmpty) return null;
    return rows.first.values.first;
  }

  /// 单张年度表的序列（按 id），只取存在的列。行按 timestamp 升序。要全历史请用 [mergedSeries]。
  List<Map<String, Object?>> series(String table, int id, [List<String>? columns]) {
    final cols = columnsOf(table);
    final wanted = columns == null ? cols : columns.where(cols.contains).toList();
    if (wanted.isEmpty) return [];
    final sql = 'select timestamp, ${wanted.map((c) => '"$c"').join(', ')} from "$table" where id = ? order by timestamp';
    final stmt = _db.prepare(sql);
    final rows = stmt.select([id]);
    final names = ['year', ...wanted];
    final out = <Map<String, Object?>>[];
    for (final r in rows) {
      final m = <String, Object?>{};
      final vals = r.values.toList();
      for (var i = 0; i < names.length; i++) {
        m[names[i]] = i == 0 ? ((vals[i] as num?)?.toDouble() ?? 0) : vals[i];
      }
      out.add(m);
    }
    stmt.dispose();
    return out;
  }

  /// **全历史序列**：合并全部采样间隔表（1/5/10/50/100…年）。
  ///
  /// 统计库按“越近越细”分表保存：`XxxYearly1` 只存最近约 10 年、`XxxYearly5` 最近约 50 年、
  /// `XxxYearly10/50/100` 覆盖更早历史。只读最细表会只剩“近几十年”。合并时同一 timestamp
  /// 以更细的表为准。`[onlyIds]` 为空则取全表（World 等无 id 实体用 null 列）。
  List<Map<String, Object?>> mergedSeries(String entity, {int? id, List<String>? columns}) {
    final rowsByYear = <num, Map<String, Object?>>{};
    for (final i in intervals) {
      final t = '${entity}Yearly$i';
      if (!tables.contains(t)) continue;
      final cols = columnsOf(t);
      final wanted = columns == null ? cols : columns.where(cols.contains).toList();
      if (wanted.isEmpty) continue;
      final hasId = cols.contains('id');
      final rows = id == null || !hasId
          ? _db.select('select timestamp, ${wanted.map((c) => '"$c"').join(', ')} from "$t"')
          : _db.select('select timestamp, ${wanted.map((c) => '"$c"').join(', ')} from "$t" where id = ?', [id]);
      for (final r in rows) {
        final vals = r.values.toList();
        final ts = vals[0];
        if (ts is! num) continue;
        final key = ts.roundToDouble();
        if (rowsByYear.containsKey(key)) continue; // 更细的表优先（intervals 从细到粗）
        final m = <String, Object?>{'year': ts.toDouble()};
        for (var k = 1; k < vals.length; k++) {
          m[wanted[k - 1]] = vals[k];
        }
        rowsByYear[key] = m;
      }
    }
    final keys = rowsByYear.keys.toList()..sort();
    return [for (final k in keys) rowsByYear[k]!];
  }

  /// 全表读取（小表用，如 KingdomData / WorldYearly）。
  List<Map<String, Object?>> all(String table, {String? orderBy, int? limit}) {
    if (!tables.contains(table)) return [];
    final rows = _db.select('select * from "$table"${orderBy == null ? '' : ' order by $orderBy'}${limit == null ? '' : ' limit $limit'}');
    return rows.map((r) => Map<String, Object?>.from(r)).toList();
  }

  /// 事件日志（WorldLogMessage）。`sinceYear` 之前的不取。
  List<LogEvent> logEvents({int limit = 2000, double? sinceTicks}) {
    if (!tables.contains('WorldLogMessage')) return [];
    final rows = sinceTicks == null
        ? _db.select('select * from WorldLogMessage order by timestamp desc limit ?', [limit])
        : _db.select('select * from WorldLogMessage where timestamp >= ? order by timestamp desc limit ?', [sinceTicks, limit]);
    return rows.map((r) => LogEvent.fromRow(r.values.toList())).toList();
  }

  List<Map<String, Object?>> query(String sql, [List<Object?> params = const []]) {
    final stmt = _db.prepare(sql);
    final rows = stmt.select(params.isEmpty ? const [] : params);
    final out = rows.map((r) => Map<String, Object?>.from(r)).toList();
    stmt.dispose();
    return out;
  }
}
