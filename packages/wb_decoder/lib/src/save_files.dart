import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'stats_db.dart';

/// 一个存档包 = 4 类文件（WorldBox 导出时文件名带随机前缀）：
///   `*_map.meta`  明文 JSON（存档概览/计数）
///   `*_map.wbox`  zlib 压缩 JSON（完整地图，含模组 custom_data）
///   `*_map.wbax`  明文 JSON（旧版/另一导出格式，内容同 wbox）
///   `*_map_stats.s3db`  SQLite 统计库
///   `*_chronicle.dat`   gzip(CHRN v4 二进制)（可选）
class SaveBundle {
  SaveBundle({required this.metaPath, required this.mapPath, required this.statsPath, this.chroniclePath, this.previewPath, String? label}) : _label = label;

  final String? metaPath;
  final String mapPath;
  final String statsPath;
  final String? chroniclePath;
  final String? previewPath;
  /// 存档名（显示用）。resolve 时按文件夹/文件名生成并去重；未指定时由文件名推算。
  final String? _label;

  /// 从目录（递归）或一组文件路径自动配对。
  ///
  /// WorldBox 导出的文件名通常是通用的 `map.wbox` / `map_stats.s3db`，不能靠文件名区分多次导出。
  /// 策略：先按“文件修改时间”聚类（同一批导出的文件时间相差秒级，阈值 [mtimeToleranceSeconds]），
  /// 每簇内 map（wbox 优先于 wbax）+ s3db 即一档；meta/chronicle/preview 按簇归入。
  /// 若一簇里混入多份存档（同一世界的多次导出，或经传输后修改时间相同），先按所在文件夹拆分，
  /// 再按“地图年份 ↔ 统计库最后记录年份”就近配对。同名存档自动加序号，避免输出互相覆盖。
  /// 结果按地图文件修改时间倒序。
  static List<SaveBundle> resolve(List<String> inputs, {int mtimeToleranceSeconds = 90}) {
    final files = <String>[];
    final seen = <String>{};
    for (final p0 in inputs) {
      final p = normalizePath(p0);
      final e = FileSystemEntity.typeSync(p);
      if (e == FileSystemEntityType.directory) {
        // 递归扫描：用户常把每次导出放在各自的子文件夹里
        for (final f in Directory(p).listSync(recursive: true)) {
          if (!FileSystemEntity.isFileSync(f.path)) continue;
          final n = normalizePath(f.path);
          if (seen.add(n)) files.add(n);
        }
      } else if (e == FileSystemEntityType.file && seen.add(p)) {
        files.add(p);
      }
    }
    files.sort();
    final typed = <_TypedFile>[];
    for (final f in files) {
      final t = _classify(f);
      if (t != null) typed.add(_TypedFile(f, t, FileStat.statSync(f).modified));
    }
    typed.sort((a, b) => a.modified.compareTo(b.modified));
    // 时间聚类
    final clusters = <List<_TypedFile>>[];
    final tol = Duration(seconds: mtimeToleranceSeconds);
    for (final t in typed) {
      if (clusters.isNotEmpty && t.modified.difference(clusters.last.last.modified).abs() <= tol) {
        clusters.last.add(t);
      } else {
        clusters.add([t]);
      }
    }
    final bundles = <SaveBundle>[];
    for (final c in clusters) {
      final maps = c.where((f) => f.kind == _Kind.map).toList();
      final stats = c.where((f) => f.kind == _Kind.stats).toList();
      if (maps.isEmpty || stats.isEmpty) continue;
      if (maps.length == 1 && stats.length == 1) {
        bundles.add(_bundle(maps.first, stats.first, c));
        continue;
      }
      // 同一时间簇里出现多份存档（同一世界的多次导出、或经网盘/聊天工具传输导致修改时间相同）：
      // ① 优先按所在文件夹拆分；② 否则按"地图年份 ↔ 统计库最后记录年份"配对。
      final groups = <String, List<_TypedFile>>{};
      for (final f in c) {
        groups.putIfAbsent(_dir(f.path), () => []).add(f);
      }
      if (groups.length > 1 && groups.values.every((g) => g.where((f) => f.kind == _Kind.map).length == 1 && g.where((f) => f.kind == _Kind.stats).length == 1)) {
        for (final g in groups.values) {
          bundles.add(_bundle(g.firstWhere((f) => f.kind == _Kind.map), g.firstWhere((f) => f.kind == _Kind.stats), g));
        }
        continue;
      }
      // 按年份配对（地图取人物最新 created_time；统计库取年度表最大 timestamp）
      final mapYear = <_TypedFile, int?>{for (final m in maps) m: _mapYear(m.path)};
      final statYear = <_TypedFile, int?>{for (final s in stats) s: _statsYear(s.path)};
      final used = <_TypedFile>{};
      final mapsSorted = maps.toList()..sort((a, b) => (mapYear[a] ?? 0).compareTo(mapYear[b] ?? 0));
      for (final m in mapsSorted) {
        _TypedFile? best;
        var bestD = 1 << 30;
        for (final s in stats) {
          if (used.contains(s)) continue;
          final d = ((mapYear[m] ?? 0) - (statYear[s] ?? 0)).abs();
          final tie = best == null || d < bestD || (d == bestD && s.path.endsWith('.s3db') && !best.path.endsWith('.s3db'));
          if (tie) {
            best = s;
            bestD = d;
          }
        }
        if (best == null) break;
        used.add(best);
        bundles.add(_bundle(m, best, c));
      }
    }
    // 标签去重：同名存档（如都叫 map.wbox）按年份/序号区分，避免输出目录互相覆盖
    final labelCount = <String, int>{};
    final out = <SaveBundle>[];
    for (final b in bundles) {
      final base = _labelBase(b.mapPath);
      final n = (labelCount[base] ?? 0) + 1;
      labelCount[base] = n;
      out.add(SaveBundle(metaPath: b.metaPath, mapPath: b.mapPath, statsPath: b.statsPath, chroniclePath: b.chroniclePath, previewPath: b.previewPath, label: n == 1 ? base : '${base}_$n'));
    }
    out.sort((a, b) => FileStat.statSync(b.mapPath).modified.compareTo(FileStat.statSync(a.mapPath).modified));
    return out;
  }

  /// 路径归一化：相对路径按进程工作目录补全为绝对路径。
  ///
  /// 不能走 `Uri.base.resolve(p).toFilePath()`：Windows 文件对话框/`listSync` 返回的
  /// `C:\Users\...` 会被 Uri 把盘符当成 scheme（"c URI"），`toFilePath` 直接抛
  /// `Unsupported operation`，导致桌面端选完存档后永远识别不到。带盘符的绝对路径原样返回。
  static String normalizePath(String p) {
    final s = p.trim();
    if (s.isEmpty) return s;
    if (_windowsAbs.hasMatch(s)) return s; // C:\... 或 C:/...，或 UNC \\server\share
    return File(s).isAbsolute ? s : File(s).absolute.path;
  }

  static final RegExp _windowsAbs = RegExp(r'^([A-Za-z]:[\\/]|\\\\)');

  static String _dir(String p) => p.replaceAll('\\', '/').split('/').reversed.skip(1).first;

  static SaveBundle _bundle(_TypedFile map, _TypedFile stats, List<_TypedFile> cluster) {
    _TypedFile? attach(_Kind k) {
      final same = cluster.where((f) => f.kind == k && _dir(f.path) == _dir(map.path)).toList();
      if (same.isNotEmpty) return same.first;
      _TypedFile? best;
      for (final f in cluster.where((f) => f.kind == k)) {
        if (best == null || f.modified.difference(map.modified).abs() < best.modified.difference(map.modified).abs()) best = f;
      }
      return best;
    }

    // 缩略图优先小图（preview_small.png），其次 preview.png
    final previews = cluster.where((f) => f.kind == _Kind.preview && _dir(f.path) == _dir(map.path)).toList();
    final preview = previews.isEmpty
        ? null
        : previews.firstWhere((f) => f.path.toLowerCase().contains('small'), orElse: () => previews.first);
    return SaveBundle(
      metaPath: attach(_Kind.meta)?.path,
      mapPath: map.path,
      statsPath: stats.path,
      chroniclePath: attach(_Kind.chronicle)?.path,
      previewPath: preview?.path,
    );
  }

  /// 标签：文件名去掉 `_map.wbox/.wbax`；若只是 `map.wbox` 这类通用名，用所在文件夹名。
  static String _labelBase(String mapPath) {
    final parts = mapPath.replaceAll('\\', '/').split('/');
    final base = parts.last.replaceFirst(RegExp(r'(_map)?\.(wbox|wbax)$'), '');
    if (base.isEmpty || base == 'map') {
      // 文件夹名也无意义时（如手机文件选择器的缓存目录）统一叫 map，由调用方按年份/序号区分
      const generic = {'file_picker', 'cache', 'tmp', 'Download', 'Downloads', 'Documents'};
      final dir = parts.length >= 2 ? parts[parts.length - 2] : '';
      return dir.isEmpty || generic.contains(dir) ? 'map' : dir;
    }
    return base;
  }

  /// 地图年份（解析地图 JSON；失败返回 null）。
  static int? _mapYear(String path) {
    try {
      return currentYear(SaveReader.readJson(path));
    } catch (_) {
      return null;
    }
  }

  /// 统计库最后记录年份（年度表最大 timestamp；失败返回 null）。
  static int? _statsYear(String path) {
    try {
      final db = StatsDb.open(path);
      try {
        var best = 0;
        for (final i in StatsDb.intervals) {
          for (final entity in const ['World', 'Kingdom', 'City']) {
            final t = '${entity}Yearly$i';
            if (!db.tables.contains(t)) continue;
            final v = db.query('select max(timestamp) from "$t"').first.values.first;
            if (v is num && v > best) best = v.toInt();
          }
        }
        // 年度表的 timestamp 单位是“年”（事件日志才是 ticks）
        return best == 0 ? null : best;
      } finally {
        db.close();
      }
    } catch (_) {
      return null;
    }
  }

  /// 当前存档年份（ticks/60，取 actors 的最大 created_time；无则 0）。
  static int currentYear(Map<String, dynamic> world) {
    var max = 0.0;
    final actors = world['actors_data'];
    if (actors is List) {
      for (final a in actors) {
        if (a is Map && a['created_time'] is num && (a['created_time'] as num) > max) max = (a['created_time'] as num).toDouble();
      }
    }
    return (max / 60).round();
  }

  String get label => _label ?? _labelBase(mapPath);
}

/// 读 JSON 文件：明文或 zlib 压缩，自动识别。
class SaveReader {
  SaveReader._();

  static Map<String, dynamic> readJson(String path) {
    final bytes = File(path).readAsBytesSync();
    return decodeJson(bytes, path);
  }

  static Map<String, dynamic> decodeJson(Uint8List bytes, String name) {
    if (bytes.isEmpty) throw FormatException('空文件：$name');
    if (bytes[0] == 0x7b /* '{' */) {
      return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    }
    if (bytes[0] == 0x78 /* zlib 0x78 */) {
      final out = ZLibCodec().decode(bytes);
      return jsonDecode(utf8.decode(out as Uint8List)) as Map<String, dynamic>;
    }
    if (bytes[0] == 0x1f && bytes.length > 1 && bytes[1] == 0x8b) {
      final out = gzip.decode(bytes);
      return jsonDecode(utf8.decode(out as Uint8List)) as Map<String, dynamic>;
    }
    // 兜底：按 utf-8 文本尝试
    return jsonDecode(utf8.decode(bytes, allowMalformed: true)) as Map<String, dynamic>;
  }

  /// chronicle.dat：gzip 解压后为 'CHRN' v4 二进制。此处只解析头部（地图尺寸/段数），
  /// 主体结构未破译。事件日志请用统计库 `WorldLogMessage`。
  static ChronicleHeader readChronicle(String path) {
    final bytes = File(path).readAsBytesSync();
    final out = bytes[0] == 0x1f ? gzip.decode(bytes) as Uint8List : bytes;
    final bd = ByteData.sublistView(out);
    final magic = ascii.decode(out.sublist(0, 4), allowInvalid: true);
    return ChronicleHeader(
      magic: magic,
      version: bd.getUint32(4, Endian.little),
      pixelWidth: bd.getUint32(8, Endian.little),
      pixelHeight: bd.getUint32(12, Endian.little),
      tileWidth: bd.getUint32(16, Endian.little),
      tileHeight: bd.getUint32(20, Endian.little),
      sectionCount: bd.getUint32(24, Endian.little),
      decodedBytes: out.length,
    );
  }
}

class ChronicleHeader {
  ChronicleHeader({required this.magic, required this.version, required this.pixelWidth, required this.pixelHeight, required this.tileWidth, required this.tileHeight, required this.sectionCount, required this.decodedBytes});
  final String magic;
  final int version;
  final int pixelWidth;
  final int pixelHeight;
  final int tileWidth;
  final int tileHeight;
  final int sectionCount;
  final int decodedBytes;

  @override
  String toString() => 'ChronicleHeader($magic v$version ${pixelWidth}x${pixelHeight}px / ${tileWidth}x$tileHeight tiles, $sectionCount sections, $decodedBytes bytes)';
}

enum _Kind { map, stats, meta, chronicle, preview }

class _TypedFile {
  _TypedFile(this.path, this.kind, this.modified);
  final String path;
  final _Kind kind;
  final DateTime modified;
}

_Kind? _classify(String path) {
  final p = path.replaceAll('\\', '/').toLowerCase();
  if (p.endsWith('_map.wbox') || p.endsWith('_map.wbax') || p.endsWith('.wbox') || p.endsWith('.wbax')) return _Kind.map;
  if (p.endsWith('_map_stats.s3db') || p.endsWith('.s3db')) return _Kind.stats;
  if (p.endsWith('_map.meta') || p.endsWith('.meta')) return _Kind.meta;
  if (p.endsWith('_chronicle.dat') || p.endsWith('chronicle.dat')) return _Kind.chronicle;
  // 缩略图：游戏存档目录里就叫 preview.png / preview_small.png（无前缀），导出文件可能带随机前缀
  final name = p.substring(p.lastIndexOf('/') + 1);
  if (name == 'preview.png' || name == 'preview_small.png' || p.endsWith('_preview.png') || p.endsWith('_preview_small.png')) return _Kind.preview;
  return null;
}
