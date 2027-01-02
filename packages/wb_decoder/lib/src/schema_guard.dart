/// 版本探测与告警。解码器不因缺字段崩溃，问题都收集到这里，报告的"附录·解析告警"直接展示。
class SchemaGuard {
  SchemaGuard();

  final warnings = <String>[];
  String? saveVersion;
  String? gameVersion;
  final modVersions = <String, String>{};
  final missing = <String>[];

  void warn(String msg) => warnings.add(msg);

  void missingField(String where, String field) {
    final k = '$where.$field';
    if (!missing.contains(k)) missing.add(k);
  }

  void inspectMeta(Map<String, dynamic>? meta) {
    if (meta == null) {
      missing.add('meta');
      return;
    }
    saveVersion = '${meta['saveVersion'] ?? '?'}';
    final st = meta['mapStats'];
    if (st is Map && st['version'] != null) gameVersion = '${st['version']}';
    final mods = meta['modsActive'];
    if (mods is List) {
      for (final m in mods) {
        if (m is Map) {
          modVersions['${m['id'] ?? m['name'] ?? '?'}'] = '${m['version'] ?? '?'}';
        } else {
          modVersions['$m'] = '';
        }
      }
    }
  }

  /// 地图 JSON 顶层必须有的键。
  static const requiredTopKeys = ['cities', 'actors_data', 'kingdoms', 'wars', 'alliances'];

  void inspectWorld(Map<String, dynamic> world) {
    for (final k in requiredTopKeys) {
      if (!world.containsKey(k)) missing.add('map.$k');
    }
    final w = world['width'];
    final h = world['height'];
    if (w is! num || h is! num) warn('地图缺少 width/height');
    if (!world.containsKey('actors_data') && world['actors'] is List) {
      warn('这是旧版（v13/v16 及更早）存档结构：单位在 actors[].status 中，字段名也不同。'
          '本工具目前只支持 v17+ 的 actors_data 结构，无法完整解析；请用游戏最新版本重新导出存档。');
    }
  }

  Map<String, Object?> toJson() => {
        'saveVersion': saveVersion,
        'gameVersion': gameVersion,
        'mods': modVersions,
        'missing': missing,
        'warnings': warnings,
      };
}
