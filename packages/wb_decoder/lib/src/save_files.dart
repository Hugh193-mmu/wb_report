import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// 一个存档包 = 4 类文件（WorldBox 导出时文件名带随机前缀）：
///   `*_map.meta`  明文 JSON（存档概览/计数）
///   `*_map.wbox`  zlib 压缩 JSON（完整地图，含模组 custom_data）
///   `*_map.wbax`  明文 JSON（旧版/另一导出格式，内容同 wbox）
///   `*_map_stats.s3db`  SQLite 统计库
///   `*_chronicle.dat`   gzip(CHRN v4 二进制)（可选）
class SaveBundle {
  SaveBundle({required this.metaPath, required this.mapPath, required this.statsPath, this.chroniclePath, this.previewPath});

  final String? metaPath;
  final String mapPath;
  final String statsPath;
  final String? chroniclePath;
  final String? previewPath;

  /// 从目录（或一组文件路径）自动配对。
  ///
  /// WorldBox 导出时每个文件带**不同的随机前缀**，不能按文件名配对；且用户常把多个存档混在一个目录。
  /// 策略：先按"文件修改时间"聚类（同一批导出的文件时间相差很小，阈值 [mtimeToleranceSeconds]），
  /// 每簇内 map（wbox 优先于 wbax）+ s3db 即一档；meta/chronicle/preview 按簇归入。
  /// 结果按地图文件修改时间倒序。
  static List<SaveBundle> resolve(List<String> inputs, {int mtimeToleranceSeconds = 90}) {
    final files = <String>[];
    for (final p in inputs) {
      final e = FileSystemEntity.typeSync(p);
      if (e == FileSystemEntityType.directory) {
        for (final f in Directory(p).listSync(recursive: false)) {
          if (FileSystemEntity.isFileSync(f.path)) files.add(f.path);
        }
      } else if (e == FileSystemEntityType.file) {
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
      _TypedFile? pick(_Kind k) {
        _TypedFile? best;
        for (final f in c) {
          if (f.kind == k && (best == null || f.path.endsWith('.wbox'))) best = f;
        }
        return best;
      }
      final map = pick(_Kind.map);
      final stats = pick(_Kind.stats);
      if (map == null || stats == null) continue;
      bundles.add(SaveBundle(
        metaPath: pick(_Kind.meta)?.path,
        mapPath: map.path,
        statsPath: stats.path,
        chroniclePath: pick(_Kind.chronicle)?.path,
        previewPath: pick(_Kind.preview)?.path,
      ));
    }
    bundles.sort((a, b) => FileStat.statSync(b.mapPath).modified.compareTo(FileStat.statSync(a.mapPath).modified));
    return bundles;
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

  String get label {
    final base = mapPath.replaceAll('\\', '/').split('/').last;
    return base.replaceFirst(RegExp(r'_map\.(wbox|wbax)$'), '');
  }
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
  if (p.endsWith('_preview.png') || p.endsWith('_preview_small.png')) return _Kind.preview;
  return null;
}
