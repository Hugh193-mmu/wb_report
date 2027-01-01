import '../src/rle.dart';
import '../src/mod_fields.dart';

/// 模组 `vd_region3`：地图级"按地形划分"的辖区表（一行一辖区，23 字段）。
///
/// 字段可信度（✅ 确定 / ⚠️ 部分过期 / 🔶 推测 / ❓ 未知），详见 docs/字段字典.md：
///  f0 id ✅ | f1 版本标记 🔶 | f2 id-1 ✅ | f3 像素数 ⚠️（前 5 块与像素图一致，其余为生成时旧值）
///  f4,f5 中心(像素) ⚠️ | f6 生态码 🔶 | f7 最后改动年份 ✅ | f8 气候分区码 🔶 | f9 面积(旧) ⚠️
///  f10 恒0 | f11 指标(250–350) 🔶 | f12–f14 三组计数器(f13=f12-f14) ❓ | f15=f8 | f16 恒0
///  f17 主种族 ✅ | f18 文化标签 ✅ | f19 标记(0–7) ❓ | f20 恒0 | f21 最后改动时间(分钟) ✅ | f22 状态位
class RegionRecord {
  RegionRecord(List<String> f)
      : id = int.parse(f[0]),
        flag1 = int.tryParse(f[1]) ?? 0,
        indexPlusOne = int.tryParse(f[2]),
        pixelCount = int.tryParse(f[3]) ?? 0,
        centerXpx = int.tryParse(f[4]) ?? 0,
        centerYpx = int.tryParse(f[5]) ?? 0,
        ecoCode = int.tryParse(f[6]),
        lastEditYear = int.tryParse(f[7]),
        zoneCode = int.tryParse(f[8]),
        areaOld = int.tryParse(f[9]),
        f10 = int.tryParse(f[10]),
        metric11 = int.tryParse(f[11]),
        counter12 = int.tryParse(f[12]),
        counter13 = int.tryParse(f[13]),
        counter14 = int.tryParse(f[14]),
        zoneCode15 = int.tryParse(f[15]),
        species = f.length > 17 ? f[17] : null,
        cultureId = f.length > 18 ? int.tryParse(f[18]) : null,
        flag19 = f.length > 19 ? int.tryParse(f[19]) : null,
        lastEditMinutes = f.length > 21 ? double.tryParse(f[21]) : null,
        raw = List<String>.from(f);

  final int id;
  final int flag1;
  final int? indexPlusOne;
  final int pixelCount;
  final int centerXpx;
  final int centerYpx;
  final int? ecoCode;
  final int? lastEditYear;
  final int? zoneCode;
  final int? areaOld;
  final int? f10;
  final int? metric11;
  final int? counter12;
  final int? counter13;
  final int? counter14;
  final int? zoneCode15;
  final String? species;
  final int? cultureId;
  final int? flag19;
  final double? lastEditMinutes;
  final List<String> raw;

  /// 表中序号（第 n 行，1 起）= 像素图中的取值。
  late final int ordinal;
  double get centerX => centerXpx / 8.0;
  double get centerY => centerYpx / 8.0;
  bool get isSea => id == 1;
}

/// 辖区像素图（`vd_region3_tiles`）。
class RegionMap {
  RegionMap({required this.width, required this.height, required this.values, required this.warnings, required this.pixelWidth, required this.pixelHeight});

  final int width; // 格（120）
  final int height; // 格（104）
  final int pixelWidth; // 960
  final int pixelHeight; // 832
  final List<int> values; // 像素级，行优先；值 = RegionRecord.ordinal，1 = 海
  final List<String> warnings;

  int atTile(int tx, int ty) {
    final px = (ty * 8 + 4) * pixelWidth + tx * 8 + 4;
    if (px < 0 || px >= values.length) return 0;
    return values[px];
  }

  int atPixel(int x, int y) {
    if (x < 0 || y < 0 || x >= pixelWidth || y >= pixelHeight) return 0;
    return values[y * pixelWidth + x];
  }

  /// 每个取值的格数（按格中心像素统计）。
  Map<int, int> tileCounts() {
    final c = <int, int>{};
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final v = atTile(x, y);
        c[v] = (c[v] ?? 0) + 1;
      }
    }
    return c;
  }

  /// 像素数（当前真实值，用于与表中 pixelCount 对照）。
  Map<int, int> pixelCounts() {
    final c = <int, int>{};
    for (final v in values) {
      c[v] = (c[v] ?? 0) + 1;
    }
    return c;
  }

  /// 某取值的质心（格）。
  ({double x, double y})? centroid(int value) {
    var sx = 0.0, sy = 0.0, n = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (atTile(x, y) == value) {
          sx += x;
          sy += y;
          n++;
        }
      }
    }
    if (n == 0) return null;
    return (x: sx / n, y: sy / n);
  }
}

/// 辖区整体（表 + 像素图 + 天气）。
class RegionData {
  RegionData({required this.records, required this.map, required this.weather, required this.header, required this.warnings});

  final List<RegionRecord> records;
  final RegionMap? map;
  final Map<int, WeatherRecord> weather; // 辖区 id → 天气
  final String header;
  final List<String> warnings;

  static const keyTable = 'vd_region3';
  static const keyTiles = 'vd_region3_tiles';
  static const keyWeather = 'vd_region_weather';
  static const keyDim = 'vd_region3_tile_dim';

  /// 从地图 JSON 解析。`mapStats.custom_data.custom_data_string` 内含模组字段。
  static RegionData fromMapJson(Map<String, dynamic> world) {
    final warnings = <String>[];
    final stats = world['mapStats'];
    final cds = stats is Map ? stats['custom_data'] : null;
    final str = cds is Map ? cds['custom_data_string'] : null;
    if (str is! Map) {
      warnings.add('无 mapStats.custom_data_string：该档不含模组辖区数据');
      return RegionData(records: [], map: null, weather: const {}, header: '', warnings: warnings);
    }
    final table = str[keyTable] as String? ?? '';
    final lines = table.split('\n');
    final header = lines.isEmpty ? '' : lines[0];
    final records = <RegionRecord>[];
    for (final l in lines.skip(1)) {
      if (l.trim().isEmpty) continue;
      final f = l.split(',');
      if (f.length < 10) {
        warnings.add('辖区行字段不足（${f.length}）：${l.length > 40 ? l.substring(0, 40) : l}');
        continue;
      }
      records.add(RegionRecord(f));
    }
    for (var i = 0; i < records.length; i++) {
      records[i].ordinal = i + 1;
    }

    var pxW = 960, pxH = 832;
    final dim = str[keyDim];
    if (dim is String) {
      final p = dim.split(',').map((e) => int.tryParse(e) ?? 0).toList();
      if (p.length >= 2) {
        pxW = p[0];
        pxH = p[1];
      }
    }
    RegionMap? map;
    final tiles = str[keyTiles];
    if (tiles is String && tiles.isNotEmpty) {
      final r = RleDecoder.decodeBase64(tiles);
      warnings.addAll(r.warnings.map((w) => 'tiles: $w'));
      if (r.values.length != pxW * pxH) {
        warnings.add('像素图长度 ${r.values.length} ≠ $pxW×$pxH');
      }
      map = RegionMap(width: pxW ~/ 8, height: pxH ~/ 8, values: r.values, warnings: r.warnings, pixelWidth: pxW, pixelHeight: pxH);
    } else {
      warnings.add('无 $keyTiles：无法得到真实辖区边界');
    }

    final weather = <int, WeatherRecord>{};
    final w = str[keyWeather];
    if (w is String) {
      for (final line in w.split('\n')) {
        final f = line.split(',');
        if (f.length >= 3) {
          final id = int.tryParse(f[0]);
          if (id == null) continue;
          weather[id] = WeatherRecord(regionId: id, type: int.tryParse(f[1]) ?? 0, intensity: int.tryParse(f[2]) ?? 0);
        }
      }
    }
    return RegionData(records: records, map: map, weather: weather, header: header, warnings: warnings);
  }

  RegionRecord? byId(int id) {
    for (final r in records) {
      if (r.id == id) return r;
    }
    return null;
  }

  RegionRecord? byOrdinal(int ordinal) {
    for (final r in records) {
      if (r.ordinal == ordinal) return r;
    }
    return null;
  }

  /// 坐标（格）→ 辖区。有像素图用像素图，否则按最近中心。
  RegionRecord? regionAt(double tx, double ty) {
    if (records.isEmpty) return null;
    if (map != null) {
      return byOrdinal(map!.atTile(tx.floor(), ty.floor()));
    }
    RegionRecord? best;
    var bestD = double.infinity;
    for (final r in records) {
      final d = (r.centerX - tx) * (r.centerX - tx) + (r.centerY - ty) * (r.centerY - ty);
      if (d < bestD) {
        bestD = d;
        best = r;
      }
    }
    return best;
  }
}

class WeatherRecord {
  WeatherRecord({required this.regionId, required this.type, required this.intensity});
  final int regionId;
  final int type; // 模组未存图例：需在游戏内对照
  final int intensity;
}

/// 编年日志事件（统计库 WorldLogMessage）。
class LogEvent {
  LogEvent.fromRow(List<Object?> r)
      : assert(r.length >= 10),
        assetId = r[0] as String,
        timestamp = (r[1] as num?)?.toDouble() ?? 0,
        special1 = r[2] as String?,
        special2 = r[3] as String?,
        special3 = r[4] as String?,
        unitId = r[8] as int?,
        kingdomId = r[9] as int?,
        x = r[10] as int?,
        y = r[11] as int?;

  final String assetId;
  final double timestamp; // ticks
  final String? special1;
  final String? special2;
  final String? special3;
  final int? unitId;
  final int? kingdomId;
  final int? x;
  final int? y;

  double get year => Mod.years(timestamp);
}
