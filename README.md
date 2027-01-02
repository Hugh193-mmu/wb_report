# wb_report —— WorldBox 存档报告生成器

一键读取 WorldBox 存档（含模组数据），解码全部文件，生成"世界报告"：政治、战争、经济、文化宗教、地理辖区、瘟疫健康、历史年表，含图表与地图。报告是**自包含 HTML**（内联 SVG，无外部依赖），手机和电脑都能直接打开；同时输出 Markdown。

> 非官方工具，仅读取本地存档文件，不包含任何游戏/模组资源。

## 现状（v0.3.8，Windows + Android）

v0.3.8 更新：Windows 桌面版去掉无效的"分享 HTML"按钮（绿色版 Win32 程序没有包身份，系统 Share 面板弹不出来），改为「打开文件所在位置」——在资源管理器里选中 报告.html，再自行拖进 QQ / 微信 / 邮件；Android 端保持「分享 HTML」不变。

v0.3.7 更新：**修复 Windows 桌面版选完存档后无反应**（路径归一化走 Uri 把盘符当成 "c URI"，现改为 dart:io 解析，并加回归测试）；修复存档目录里的 `preview.png` 缩略图识别不到；修复 Markdown 报告里 note 显示成 `Instance of 'TableBlock'.note`；桌面端已选存档标签可点 × 移除，新增「清空已选」，结果与所选存档保持一致。CI：推 `v*` tag 自动把 Windows zip 与 Android APK 挂到 GitHub Release（`contents: write` 仅给两个构建 job），手动触发可填 `release_tag` 指定挂到哪个 Release。

v0.3.6 更新：**内容补齐**（参考同类工具的内容口径）——新增「家族与人种」章节（氏族、人种构成、名人档案）；政治章节新增历代统治者（原版 past_rulers，所有国家）与已灭亡国家（统计库 KingdomData）；总览新增世界累计统计与死因分布；附录新增「数据自检与口径」（sex 编码、姓氏/家族/文化/宗教/语言/人种继承方向自动核对）。CLI 新增 `--list`（列存档）、`--json`（导出结构化数据）、`--full`（不截断长表）；旧版（v13/16）存档给出明确提示。版本号 v0.3.6（暂定，发布前可改）。

v0.3.5.2 更新：**界面与报告全面改版**——应用改为深色现代 UI（步骤条、运行日志、报告速览图表）；HTML 报告改为渐变页头 + 指标卡 + 卡片化章节，**默认深色主题**，页面右下角浮动按钮可切换 深色 / 浅色 / 跟随系统（浏览器记忆），App 内可选"报告主题：深色 / 浅色"，命令行 `--theme dark|light|auto`。配色集中在 `packages/wb_render/lib/src/report_theme.dart`，想自定义改这两个颜色表即可。

v0.3 更新：同一套 Flutter 代码新增 **Android 版**（CI 产出 APK）。

v0.2 更新：多存档不再互相覆盖（按文件夹/年份配对，输出 `存档名·年份`）；人口等曲线覆盖**全历史**（合并各采样间隔表）；事件类型/生态/政体/账本/战争类型中文化；大事记按时间正序并标注到月；战争表附持续年数。

- [x] 解码内核：`*.wbox`（zlib JSON）、`*.wbax`、`map.meta`、`map_stats.s3db`（SQLite）、`chronicle.dat`（头部）、模组 `vd_region3`（辖区表 + **像素级边界图**）、`chinesename.*`/`vd_ttl_*`/`vd_ledger_*` 字段
- [x] 报告章节：总览 / 政治（君主更替史、账本）/ 战争 / 地理与辖区（真实边界地图、城市总表、殖民谱系）/ 瘟疫与健康 / 历史年表 / 附录（告警、口径）
- [x] 渲染：HTML（手机自适应，深色 / 浅色主题可切换、可自定义）+ Markdown + SVG
- [x] 命令行版（纯 Dart，Linux/macOS/Windows 可直接跑）
- [x] Flutter 应用：Windows 桌面版 + Android 手机版（同一代码，GitHub Actions 分别产出 exe 与 APK）
- [ ] chronicle.dat（CHRN v4）主体解码
- [x] 氏族 / 人种 / 名人档案、历代统治者、已灭亡国家、死因分布、数据自检（v0.3.6）
- [ ] 家族（families）细表、联盟/外交原始字段、世界日志全量明细、多存档对比、PDF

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
dart run bin/wb_report.dart <存档目录或文件...> --out out --theme dark   # 主题 dark（默认）/ light / auto
dart run bin/wb_report.dart <存档目录或文件...> --list                    # 只列出存档：年份 / 人口 / 国家数
dart run bin/wb_report.dart <存档目录或文件...> --full --json            # 不截断长表；额外导出 报告.json
# 输出 out/<存档名>/报告.html、报告.md、assets/*.svg
```

需要一起提供的文件（WorldBox 导出）：`*_map.wbox`（或 `.wbax`）和 `*_map_stats.s3db`；可选 `*_map.meta`、`*_chronicle.dat`。文件名通用（`map.wbox` 等），**按导出时间 + 所在文件夹 + 年份自动配对**；多次导出请放在不同文件夹。

## 仓库结构
```
packages/wb_decoder   解码层（纯 Dart，无 UI）——规格见 docs/字段字典.md
packages/wb_model      WorldSnapshot 统一数据模型
packages/wb_analysis  分析器 → 章节 + 图表规格
packages/wb_render    HTML / Markdown / SVG 渲染
apps/cli              命令行（含 bin/export_theme.dart 导出主题 CSS）
apps/desktop          Flutter 应用（Windows + Android 同一套代码；界面在 lib/ui/）
docs/preview          界面与报告预览页（仅供核对视觉效果）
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
