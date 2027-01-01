/// wb_decoder —— WorldBox 存档解码层。
///
/// 原则：只做"字节 → 结构化数据"，不猜测语义；未知字段原样保留。
/// 已验证格式（见 docs/字段字典.md）：
///  - `*.wbox`  zlib 压缩 JSON；`*.wbax` 明文 JSON；`map.meta` 明文 JSON
///  - `map_stats.s3db` SQLite（KingdomYearly*/CityYearly*/WorldLogMessage…）
///  - `chronicle.dat` gzip(CHRN v4 二进制，结构未破译，仅解析头部)
///  - 模组 `vd_region3_tiles`：1 字节头 + raw-deflate + varint(value,count) 行程
library;

export 'src/rle.dart';
export 'src/save_files.dart';
export 'src/region.dart';
export 'src/mod_fields.dart';
export 'src/stats_db.dart';
export 'src/schema_guard.dart';
