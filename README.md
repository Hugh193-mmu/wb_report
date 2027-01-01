# wb_report —— WorldBox 存档报告生成器

一键读取 WorldBox 存档（含模组数据），解码全部文件，生成"世界报告"：政治、战争、经济、文化宗教、地理辖区、瘟疫健康、历史年表，含图表与地图。报告是**自包含 HTML**（内联 SVG，无外部依赖），手机和电脑都能直接打开；同时输出 Markdown。

> 非官方工具，仅读取本地存档文件，不包含任何游戏/模组资源。

## 现状（v0.3，Windows + Android）

v0.3 更新：同一套 Flutter 代码新增 **Android 版**（CI 产出 APK）。

v0.2 更新：

v0.2 更新：多存档不再互相覆盖（按文件夹/年份配对，输出 `存档名·年份`）；人口等曲线覆盖**全历史**（合并各采样间隔表）；事件类型/生态/政体/账本/战争类型中文化；大事记按时间正序并标注到月；战争表附持续年数。

- [x] 解码内核：`*.wbox`（zlib JSON）、`*.wbax`、`map.meta`、`map_stats.s3db`（SQLite）、`chronicle.dat`（头部）、模组 `vd_region3`（辖区表 + **像素级边界图**）、`chinesename.*`/`vd_ttl_*`/`vd_ledger_*` 字段
- [x] 报告章节：总览 / 政治（君主更替史、账本）/ 战争 / 地理与辖区（真实边界地图、城市总表、殖民谱系）/ 瘟疫与健康 / 历史年表 / 附录（告警、口径）
- [x] 渲染：HTML（手机自适应）+ Markdown + SVG
- [x] 命令行版（纯 Dart，Linux/macOS/Windows 可直接跑）
- [x] Flutter 应用：Windows 桌面版 + Android 手机版（同一代码，GitHub Actions 分别产出 exe 与 APK）
- [ ] chronicle.dat（CHRN v4）主体解码
- [ ] 氏族/家族/人种章节、多存档对比、PDF

## 使用

### 方式一：桌面应用（Windows）
在 Releases 下载 `wb_report-windows.zip`，**全部解压到一个文件夹**后运行 `wb_report_app.exe`（不要在压缩包里直接点，也不要只把 exe 拖出来）→ 选择存档文件或文件夹（可多选同一世界的多次导出）→ **生成报告** → 打开/分享。

### 方式二：Android 手机版（APK）
在 Releases 下载 `wb_report-android.apk`，用手机浏览器/文件管理器打开安装（需允许"安装未知来源应用"）→ **选择存档文件**，在同一次导出里把 `map.wbox`（或 `.wbax`）和 `map_stats.s3db` 一起选中（可多选 `map.meta`、`chronicle.dat`、`preview.png`；同一世界的多次导出也可以一起选）→ **生成报告** → 点"打开报告"用浏览器查看，或点"分享"发到电脑/QQ。

- WorldBox 的导出目录通常在 `Android/data/com.superworldbox/files/...`，Android 13+ 的系统选择器可能进不去：先用系统文件管理器把导出文件夹复制到"下载"目录再选。
- 报告文件保存在应用私有目录（`Android/data/cn.wbreport.wb_report_app/files/reports`），想长期保留请用"分享"导出。

### 方式三：命令行（需 Dart SDK）
```bash
cd apps/cli
dart pub get
dart run bin/wb_report.dart <存档目录或文件...> --out out
# 输出 out/<存档名>/报告.html、报告.md、assets/*.svg
```

需要一起提供的文件（WorldBox 导出）：`*_map.wbox`（或 `.wbax`）和 `*_map_stats.s3db`；可选 `*_map.meta`、`*_chronicle.dat`。文件名通用（`map.wbox` 等），**按导出时间 + 所在文件夹 + 年份自动配对**；多次导出请放在不同文件夹。

## 仓库结构
```
packages/wb_decoder   解码层（纯 Dart，无 UI）——规格见 docs/字段字典.md
packages/wb_model      WorldSnapshot 统一数据模型
packages/wb_analysis  分析器 → 章节 + 图表规格
packages/wb_render    HTML / Markdown / SVG 渲染
apps/cli              命令行
apps/desktop          Flutter 应用（Windows + Android 同一套代码）
apps/desktop          Flutter 应用（Windows 先行；Android 复用同一套 UI）
docs/字段字典.md       存档格式与字段可信度（解码层唯一规格来源）
docs/开发计划.md       总体计划
```

## 测试
```bash
cd packages/wb_decoder
WB_TEST_DIR=<存档目录> dart test   # 黄金数据回归（私有测试集，不入库）
```

## 口径约定（报告附录同样声明）
- 60 ticks = 1 年；存档年份取人物最新 `created_time`。
- 8 像素 = 1 格；x 向东，**y 小为南**。
- 辖区边界来自模组 `vd_region3_tiles`（1 字节头 + raw-deflate + varint 行程编码），值 1 为海。
- 统计库只含现存实体；亡国损失只能从日志推断。未知字段标"推测/未知"，不作结论。

## 许可证
MIT。WorldBox 及相关模组归其各自作者所有。
