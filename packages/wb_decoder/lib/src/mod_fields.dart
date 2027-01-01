import 'dart:convert';

/// 模组字段工具（`chinesename.*` 与 `vd_*`，均挂在实体的 `custom_data_string` / `custom_data_long`）。
///
/// 全部"安全解析"：字段缺失、非 JSON、类型不符时返回 null，不抛异常。
class Mod {
  Mod._();

  static const personParts = 'chinesename.person-parts.v1';
  static const surname = 'chinesename.surname.v1';
  static const cityFounding = 'chinesename.city-founding.v1';
  static const cityOrigin = 'chinesename.city-origin.v1';
  static const cityExonyms = 'chinesename.exonyms.v1';
  static const cityMigrations = 'chinesename.city-migrations.v2';
  static const eco = 'vd_region_eco';
  static const kingdomFullName = 'chinesename.kingdom-full-name.v1';
  static const kingdomEra = 'vd_ttl_era';
  static const kingdomReigns = 'vd_ttl_hist';
  static const kingdomCurrent = 'vd_ttl_cur';
  static const kingdomLedger = 'vd_ledger_log';
  static const kingdomGov = 'vd_ttl_gov';

  /// ticks → 年（游戏 60 ticks = 1 年）。
  static double years(num? ticks) => ticks == null ? 0 : ticks / 60.0;

  static int yearInt(num? ticks) => years(ticks).round();

  static Map<String, dynamic>? customData(Map? entity, {bool long = false}) {
    if (entity == null) return null;
    final key = long ? 'custom_data_long' : 'custom_data_string';
    final v = entity[key];
    if (v is Map) return Map<String, dynamic>.from(v);
    return null;
  }

  /// 取字符串字段；若是 JSON 文本则尝试解析为对象/数组。
  static dynamic modValue(Map? entity, String field, {bool long = false}) {
    final cd = customData(entity, long: long);
    if (cd == null) return null;
    final v = cd[field];
    if (v is String) {
      final t = v.trim();
      if (t.startsWith('{') || t.startsWith('[')) {
        try {
          return jsonDecode(t);
        } catch (_) {
          return v;
        }
      }
      return v;
    }
    return v;
  }

  /// 人物中文名：person-parts 拼接 + 姓氏。
  static String personName(Map? actor) {
    if (actor == null) return '?';
    final parts = modValue(actor, personParts);
    var given = '';
    if (parts is List) {
      for (final p in parts) {
        if (p is Map && p['value'] is String) given += p['value'] as String;
      }
    } else if (parts is String) {
      given = parts;
    }
    final sur = modValue(actor, surname);
    final s = sur is String ? sur : '';
    if (given.isEmpty && s.isEmpty) return actor['name'] as String? ?? '?';
    if (s.isEmpty || given.contains(s)) return given;
    return '$given·$s';
  }

  /// 城市外号：文化 id → 名称。
  static Map<String, String> exonyms(Map? city) {
    final out = <String, String>{};
    final ex = modValue(city, cityExonyms);
    if (ex is Map) {
      ex.forEach((k, v) {
        if (v is Map && v['name'] is String) out['$k'] = v['name'] as String;
      });
    }
    return out;
  }

  /// 首次被他文化记载（firstTrade）的年份；无记录返回 null。
  static int? firstTradeYear(Map? city) {
    final ex = modValue(city, cityExonyms);
    int? min;
    if (ex is Map) {
      ex.forEach((_, v) {
        if (v is Map && v['firstTrade'] is num) {
          final t = (v['firstTrade'] as num) / 60.0;
          if (min == null || t < min!) min = t.round();
        }
      });
    }
    return min;
  }

  /// 建城年份 / 母城（殖民来源）。
  static ({int? year, String? mother}) cityFoundingInfo(Map? city) {
    final f = modValue(city, cityFounding);
    final o = modValue(city, cityOrigin);
    int? year;
    if (f is Map && f['at'] is num) year = yearInt(f['at'] as num);
    String? mother;
    if (o is Map && o['foundedAs'] is String) mother = o['foundedAs'] as String;
    return (year: year, mother: mother);
  }

  /// 城市生态构成：`grass:0.67;savanna:0.16;...` → Map。
  static Map<String, double> ecoMix(Map? city) {
    final raw = modValue(city, eco);
    final out = <String, double>{};
    if (raw is String) {
      for (final kv in raw.split(';')) {
        final i = kv.indexOf(':');
        if (i <= 0) continue;
        final v = double.tryParse(kv.substring(i + 1));
        if (v != null) out[kv.substring(0, i)] = v;
      }
    }
    return out;
  }

  /// 国家账本（`vd_ledger_log`）：行格式 `年份\t类型\t对象\t金额`。
  static List<LedgerEntry> ledger(Map? kingdom) {
    final raw = modValue(kingdom, kingdomLedger);
    final out = <LedgerEntry>[];
    if (raw is String) {
      for (final line in raw.split('\n')) {
        final f = line.split('\t');
        if (f.length < 2) continue;
        out.add(LedgerEntry(
          year: int.tryParse(f[0]) ?? 0,
          type: f[1],
          target: f.length > 2 ? f[2] : '',
          amount: f.length > 3 ? int.tryParse(f[3]) ?? 0 : 0,
        ));
      }
    }
    out.sort((a, b) => b.year.compareTo(a.year));
    return out;
  }

  /// 君主在位史（`vd_ttl_hist`，JSON 数组）。字段含义见 docs/字段字典.md。
  static List<Map<String, dynamic>> reigns(Map? kingdom) {
    final h = modValue(kingdom, kingdomReigns);
    final out = <Map<String, dynamic>>[];
    if (h is List) {
      for (final e in h) {
        if (e is Map) out.add(Map<String, dynamic>.from(e));
      }
    }
    return out;
  }

  /// 现行年号（`vd_ttl_era` → cur）。
  static String? eraName(Map? kingdom) {
    final e = modValue(kingdom, kingdomEra);
    if (e is Map && e['cur'] is String) return e['cur'] as String;
    return null;
  }
}

class LedgerEntry {
  LedgerEntry({required this.year, required this.type, required this.target, required this.amount});
  final int year;
  final String type;
  final String target;
  final int amount;
}
