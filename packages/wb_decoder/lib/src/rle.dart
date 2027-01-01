import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// 模组压缩格式（`vd_region3_tiles` / `vd_region3_zones` / `vd_region3_tile_cls`）：
///
///   base64 → bytes；第 0 字节为头（目前恒 0x00）；其后为 **raw-deflate** 流；
///   解压后为 varint 序列，两两一组 (value, count)，即行程编码。
///   `vd_region3_tiles` 展开后长度 = 960×832 = 798,720（像素级，值 1 = 海洋）。
class RleDecoder {
  RleDecoder._();

  /// 解码 base64 文本为值序列。返回 [values]（Uint8List 或 Uint16List）与告警。
  static RleResult decodeBase64(String base64Text) {
    final bytes = base64Decode(_pad(base64Text.trim()));
    return decodeBytes(bytes);
  }

  /// 解码原始字节（含 1 字节头 + raw-deflate + varint RLE）。
  static RleResult decodeBytes(Uint8List bytes) {
    final warnings = <String>[];
    if (bytes.isEmpty) return RleResult(Uint8List(0), warnings);
    final header = bytes[0];
    if (header != 0) warnings.add('RLE 头字节非 0（0x${header.toRadixString(16)}），按已知格式继续');
    final inflated = Uint8List.fromList(
      ZLibCodec(raw: true).decode(bytes.sublist(1)),
    );
    final pairs = _varints(inflated);
    if (pairs.length.isOdd) warnings.add('varint 个数为奇数（${pairs.length}），末尾不完整');
    var maxV = 0;
    var total = 0;
    for (var i = 0; i + 1 < pairs.length; i += 2) {
      if (pairs[i] > maxV) maxV = pairs[i];
      total += pairs[i + 1];
    }
    final values = maxV <= 0xff ? Uint8List(total) : Uint16List(total);
    var pos = 0;
    for (var i = 0; i + 1 < pairs.length; i += 2) {
      final v = pairs[i];
      final c = pairs[i + 1];
      for (var k = 0; k < c && pos < total; k++) {
        values[pos++] = v;
      }
    }
    if (pos != total) warnings.add('填充长度不符（$pos/$total）');
    return RleResult(values, warnings, rawInflated: inflated.length);
  }

  /// 把一维值序列重排为 [width]×[height] 的二维（行优先，行 = y，列 = x）。
  static List<List<int>> toGrid(List<int> values, int width, int height, {int? expected}) {
    final warnings = <String>[];
    if (values.length != width * height) {
      warnings.add('长度 ${values.length} ≠ $width×$height=${width * height}，按最小尺寸截断');
    }
    final grid = <List<int>>[];
    for (var y = 0; y < height; y++) {
      final start = y * width;
      final end = (start + width > values.length) ? values.length : start + width;
      grid.add(values.sublist(start, end));
    }
    return grid;
  }

  static List<int> _varints(Uint8List b) {
    final out = <int>[];
    var cur = 0, shift = 0;
    for (final x in b) {
      cur |= (x & 0x7f) << shift;
      if (x & 0x80 != 0) {
        shift += 7;
      } else {
        out.add(cur);
        cur = 0;
        shift = 0;
      }
    }
    return out;
  }

  static String _pad(String s) {
    final m = s.length % 4;
    return m == 0 ? s : s + '=' * (4 - m);
  }
}

class RleResult {
  RleResult(this.values, this.warnings, {this.rawInflated});
  final List<int> values;
  final List<String> warnings;
  final int? rawInflated;
  int get max => values.fold(0, (m, v) => v > m ? v : m);
}
