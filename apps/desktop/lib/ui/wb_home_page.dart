import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wb_analysis/wb_analysis.dart' show Fmt;
import 'package:wb_decoder/wb_decoder.dart';

import '../report_service.dart';
import 'wb_charts.dart';
import 'wb_components.dart';
import 'wb_theme.dart';

/// Android 版不能选文件夹（系统文件选择器只返回单个文件）。
bool get wbIsAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// 首页：选存档 → 生成报告 → 打开/分享。
/// 业务逻辑与 v0.2 完全一致（选文件、多存档配对、生成、打开、分享），
/// 这一版只重做视觉与布局。
class WbHomePage extends StatefulWidget {
  const WbHomePage({super.key});

  @override
  State<WbHomePage> createState() => _WbHomePageState();
}

class _WbHomePageState extends State<WbHomePage> {
  final _paths = <String>[];
  final _log = <String>[];
  List<SaveBundle> _bundles = [];
  List<GenerateResult> _results = [];
  bool _busy = false;
  String? _outRoot;
  String _theme = 'dark'; // 报告默认主题：dark / light（页面内还能随时切换）

  void _say(String s) => setState(() => _log.insert(0, s));

  Future<void> _pickFiles() async {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, dialogTitle: '选择 WorldBox 存档文件（map.wbox、map_stats.s3db 等；同一世界的多次导出可一起选）');
    if (r == null) return;
    _add(r.paths.whereType<String>().toList());
  }

  Future<void> _pickDir() async {
    final r = await FilePicker.platform.getDirectoryPath(dialogTitle: '选择存档文件夹（含子文件夹，自动配对每次导出）');
    if (r == null) return;
    _add([r]);
  }

  Future<void> _add(List<String> paths) async {
    setState(() => _paths.addAll(paths));
    await _refreshBundles('已识别');
  }

  /// 移除一个已选路径，重新识别；已生成的结果与所选存档保持一致（一并清掉）。
  Future<void> _remove(String path) async {
    setState(() => _paths.remove(path));
    await _refreshBundles('已移除 ${_baseName(path)}，');
  }

  /// 一键清空已选：回到"请先选择存档"的初始状态（结果卡片/日志一并清掉）。
  Future<void> _clearAll() async {
    setState(() {
      _paths.clear();
      _bundles = [];
      _results = [];
      _log.clear();
    });
    _say('已清空已选，当前识别 0 个存档');
  }

  Future<void> _refreshBundles(String prefix) async {
    final bundles = _paths.isEmpty ? <SaveBundle>[] : await ReportService.resolve(_paths);
    setState(() {
      _bundles = bundles;
      _results = []; // 选择变了，旧结果不再对应
    });
    _say('$prefix${prefix == '已识别' ? '' : ' '}当前识别 ${bundles.length} 个存档${bundles.isEmpty ? '' : '：${bundles.map((b) => b.label).join('、')}'}');
  }

  Future<void> _generate() async {
    if (_bundles.isEmpty) return;
    setState(() => _busy = true);
    _say('开始生成…');
    final root = _outRoot ??= '${(await getApplicationDocumentsDirectory()).path}${Platform.pathSeparator}reports';
    final results = await ReportService.generate(_bundles, root, theme: _theme);
    setState(() {
      _results = results;
      _busy = false;
    });
    for (final r in results) {
      _say(r.ok ? '✓ ${r.label}：${r.year} 年，人口 ${r.population}，${r.ms} ms → ${r.htmlPath}' : '✗ ${r.label}：${r.error!.split('\n').first}');
    }
  }

  Future<void> _open(GenerateResult r) async {
    // Android 不能直接打 file:// 链接，需经 FileProvider 交给浏览器
    if (wbIsAndroid) {
      final res = await OpenFilex.open(r.htmlPath!, type: 'text/html');
      if (res.type != ResultType.done) _say('无法打开报告：${res.message}');
      return;
    }
    final uri = Uri.file(r.htmlPath!);
    if (!await launchUrl(uri)) _say('无法打开 ${r.htmlPath}');
  }

  Future<void> _share(GenerateResult r) => Share.shareXFiles([XFile(r.htmlPath!)], text: '世界报告 · ${r.year} 年');

  /// Windows：用资源管理器打开报告所在文件夹并选中 报告.html。
  /// 绿色版 Win32 程序没有包身份，系统 Share 面板弹不出来（share_plus 在 Windows 上也会静默失败），
  /// 所以桌面端不提供"分享"，改为定位文件，用户自己拖进 QQ / 微信 / 邮件即可。
  Future<void> _showInFolder(GenerateResult r) async {
    final p = r.htmlPath;
    if (p == null) return;
    try {
      // /select,"<路径>" 需要把引号原样交给 explorer，所以走 shell 而不是参数列表（路径含中文/空格）
      await Process.run('explorer.exe /select,"$p"', <String>[], runInShell: true);
      _say('已在资源管理器中定位：$p');
    } catch (e) {
      _say('无法打开资源管理器（$e），改为打开报告所在文件夹');
      final i = p.lastIndexOf(Platform.pathSeparator);
      final dir = i <= 0 ? p : p.substring(0, i);
      try {
        await Process.run('explorer.exe', <String>[dir]);
      } catch (e2) {
        _say('打开文件夹也失败：$e2');
      }
    }
  }

  /// 当前步骤：0 选存档 / 1 解码分析 / 2 生成报告。
  int get _stage {
    if (_busy) return 1;
    if (_results.isNotEmpty) return 2;
    if (_bundles.isNotEmpty) return 1;
    return 0;
  }

  String _baseName(String p) {
    final int i = p.lastIndexOf(Platform.pathSeparator);
    final String n = i < 0 ? p : p.substring(i + 1);
    return n.length > 28 ? '${n.substring(0, 27)}…' : n;
  }

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: WbColors.surface,
        title: const Text('关于'),
        content: const Text(
          'WorldBox 存档报告生成器 v${Fmt.version}（非官方工具）\n\n'
          '仅读取本地存档，不包含任何游戏资源，也不会上传任何数据。'
          '报告内容含"推测/未知"标注，以附录的口径说明为准。',
          style: TextStyle(color: WbColors.textSecondary, height: 1.6),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WbColors.canvas,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: WbGradients.canvas),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildHeader(),
                    const SizedBox(height: 20),
                    LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints c) {
                        final Widget main = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _buildMainCard(),
                            const SizedBox(height: 16),
                            ..._buildResultCards(),
                            _buildLogCard(),
                          ],
                        );
                        final Widget side = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _buildGuideCard(),
                            const SizedBox(height: 16),
                            _buildAboutCard(),
                          ],
                        );
                        if (c.maxWidth < 880) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[main, const SizedBox(height: 16), side],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(flex: 62, child: main),
                            const SizedBox(width: 18),
                            Expanded(flex: 38, child: side),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: <Widget>[
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: WbGradients.brand,
            borderRadius: BorderRadius.circular(14),
            boxShadow: <BoxShadow>[
              BoxShadow(color: WbColors.brand.al(0.35), blurRadius: 18, offset: const Offset(0, 6)),
            ],
          ),
          child: const Icon(Icons.public, color: Colors.white, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'WorldBox 存档报告生成器',
                style: TextStyle(
                  color: WbColors.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text('本地解析 · 不上传任何数据 · v${Fmt.version}', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        WbIconButton(icon: Icons.info_outline, tooltip: '关于', onPressed: _showAbout),
      ],
    );
  }

  Widget _buildMainCard() {
    return WbCard(
      accent: WbColors.brand,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const WbSectionHeader(
            title: '一键生成世界报告',
            subtitle: '选存档 → 解码 → 打开报告，全程在本机完成',
            icon: Icons.auto_awesome,
          ),
          const SizedBox(height: 16),
          WbDropZone(
            highlight: _bundles.isNotEmpty,
            icon: Icons.cloud_upload_outlined,
            title: _bundles.isEmpty ? (wbIsAndroid ? '选择 WorldBox 导出的存档文件' : '选择存档文件或文件夹') : '已识别 ${_bundles.length} 个存档，可继续添加；点标签上的 × 可移除',
            subtitle: wbIsAndroid
                ? '在同一次导出里把 map.wbox（或 .wbax）与 map_stats.s3db 一起选中（可多选）；同一世界的多次导出会按年份自动配对'
                : '支持 map.wbox（或 .wbax）与 map_stats.s3db 成对选择；同一世界的多次导出会按年份自动配对',
            actions: Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: <Widget>[
                WbPrimaryButton(
                  label: '选择存档文件',
                  icon: Icons.folder_open,
                  onPressed: _busy ? null : _pickFiles,
                ),
                if (!wbIsAndroid)
                  WbSecondaryButton(
                    label: '选择文件夹',
                    icon: Icons.folder_shared_outlined,
                    onPressed: _busy ? null : _pickDir,
                  ),
              ],
            ),
          ),
          if (_paths.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                for (final p in _paths)
                  WbTag(
                    key: ValueKey(p),
                    label: _baseName(p),
                    icon: Icons.insert_drive_file_outlined,
                    onRemove: _busy ? null : () => _remove(p),
                    onRemoveLong: '移除 ${_baseName(p)}',
                  ),
                WbGhostButton(
                  label: '清空已选',
                  icon: Icons.delete_sweep_outlined,
                  color: WbColors.danger,
                  onPressed: _busy ? null : _clearAll,
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          WbStepper(
            steps: const <String>['选择存档', '解码分析', '生成报告'],
            currentIndex: _stage,
          ),
          const SizedBox(height: 18),
          _buildThemeSelector(),
          const SizedBox(height: 14),
          WbPrimaryButton(
            expand: true,
            loading: _busy,
            icon: Icons.auto_awesome,
            label: _busy
                ? '正在解码并生成…'
                : (_bundles.isEmpty ? (_paths.isEmpty ? '生成报告（请先选择存档）' : '生成报告（已选文件未能配对出存档，请检查是否同时选了 map.wbox 与 map_stats.s3db）') : '一键生成世界报告（${_bundles.length} 个存档）'),
            onPressed: _busy || _bundles.isEmpty ? null : _generate,
          ),
          if (_busy) ...<Widget>[
            const SizedBox(height: 14),
            const WbProgressPanel(
              title: '正在解码并生成…',
              detail: '解码运行在后台线程，界面不会卡住。',
              steps: <String>['读取存档与统计库', '解析地图 / 国家 / 战争', '渲染图表与报告'],
              doneIndex: 0,
            ),
          ],
        ],
      ),
    );
  }

  /// 报告主题：深色（默认）/ 浅色。生成后 HTML 页面内还能随时切换。
  Widget _buildThemeSelector() {
    return Row(
      children: <Widget>[
        const Icon(Icons.palette_outlined, size: 18, color: WbColors.textSecondary),
        const SizedBox(width: 8),
        const Text('报告主题', style: TextStyle(color: WbColors.textSecondary, fontSize: 13.5)),
        const Spacer(),
        SegmentedButton<String>(
          segments: const <ButtonSegment<String>>[
            ButtonSegment<String>(value: 'dark', label: Text('深色'), icon: Icon(Icons.dark_mode_outlined, size: 16)),
            ButtonSegment<String>(value: 'light', label: Text('浅色'), icon: Icon(Icons.light_mode_outlined, size: 16)),
          ],
          selected: <String>{_theme},
          showSelectedIcon: false,
          onSelectionChanged: _busy
              ? null
              : (Set<String> s) => setState(() {
                    _theme = s.first;
                    _say('报告主题：${_theme == 'dark' ? '深色' : '浅色'}（报告页面内可随时切换）');
                  }),
        ),
      ],
    );
  }

  List<Widget> _buildResultCards() {
    final List<Widget> out = <Widget>[];
    for (final r in _results) {
      out.add(WbCard(
        accent: r.ok ? WbColors.success : WbColors.danger,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (r.ok ? WbColors.success : WbColors.danger).al(0.15),
                    border: Border.all(color: (r.ok ? WbColors.success : WbColors.danger).al(0.4)),
                  ),
                  child: Icon(
                    r.ok ? Icons.check : Icons.close,
                    size: 18,
                    color: r.ok ? WbColors.success : WbColors.danger,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        r.label,
                        style: const TextStyle(
                          color: WbColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.ok ? '耗时 ${r.ms} ms · 已输出 报告.html / 报告.md' : (r.error ?? '').split('\n').first,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (r.ok) ...<Widget>[
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  WbStatTile(label: '年份', value: '${r.year}', icon: Icons.calendar_today_outlined, accent: WbColors.brand),
                  WbStatTile(label: '人口', value: '${r.population}', icon: Icons.groups_outlined, accent: WbColors.info),
                  WbStatTile(label: '耗时', value: '${r.ms} ms', icon: Icons.bolt_outlined, accent: WbColors.warning),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: <Widget>[
                  WbSecondaryButton(label: '打开报告', icon: Icons.open_in_new, onPressed: () => _open(r)),
                  if (wbIsAndroid)
                    WbGhostButton(label: '分享 HTML', icon: Icons.share, onPressed: () => _share(r))
                  else
                    WbGhostButton(label: '打开文件所在位置', icon: Icons.folder_open, onPressed: () => _showInFolder(r)),
                ],
              ),
              if (r.charts.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                _buildChartsPreview(r),
              ],
            ],
          ],
        ),
      ));
      out.add(const SizedBox(height: 16));
    }
    return out;
  }

  Widget _buildChartsPreview(GenerateResult r) {
    final List<Widget> charts = <Widget>[
      for (final b in r.charts.take(2)) WbChartCard(block: b, height: 190),
    ];
    return Container(
      padding: const EdgeInsets.all(WbSpace.md),
      decoration: BoxDecoration(
        color: WbColors.surfaceAlt.al(0.45),
        borderRadius: BorderRadius.circular(WbRadii.inner),
        border: Border.all(color: WbColors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.insights_outlined, size: 16, color: WbColors.brand),
              const SizedBox(width: 8),
              const Text(
                '报告速览',
                style: TextStyle(color: WbColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              Text('与 HTML 报告同源', style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              if (charts.length == 1 || c.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (var i = 0; i < charts.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: 16),
                      charts[i],
                    ],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: charts[0]),
                  const SizedBox(width: 18),
                  Expanded(child: charts[1]),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLogCard() {
    return WbCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          WbSectionHeader(
            title: '运行日志',
            subtitle: '${_log.length} 条记录',
            icon: Icons.terminal,
          ),
          const SizedBox(height: 12),
          WbLogConsole(lines: _log),
        ],
      ),
    );
  }

  Widget _buildGuideCard() {
    return WbCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const WbSectionHeader(title: '怎么用', subtitle: '三步出报告', icon: Icons.help_outline),
          const SizedBox(height: 14),
          _guideStep(
            1,
            '选存档',
            wbIsAndroid
                ? '在文件选择器里进入 WorldBox 导出目录，把同一次导出的 map.wbox（或 .wbax）与 map_stats.s3db 一起选中，可多选同一世界的多次导出。'
                : '把同一次导出的 map.wbox（或 .wbax）与 map_stats.s3db 一起选中，可多选；也可以直接选整个导出文件夹，软件会递归扫描并自动配对。',
          ),
          _guideStep(
            2,
            '生成',
            '按导出时间聚类配对，同一世界的多次存档逐个解码，输出可在手机和电脑打开的 HTML 报告与 Markdown。',
          ),
          _guideStep(
            3,
            wbIsAndroid ? '打开 / 分享' : '打开 / 定位文件',
            wbIsAndroid
                ? '生成完成后可直接打开 HTML 报告（深色 / 浅色可切换），或分享给好友。报告默认深色主题，可在上方选择浅色。'
                : '生成完成后可直接打开 HTML 报告（深色 / 浅色可切换），或点"打开文件所在位置"在资源管理器里选中它，再拖进 QQ / 微信 / 邮件。',
          ),
          const SizedBox(height: 14),
          WbAlertCard(
            kind: WbAlertKind.info,
            title: wbIsAndroid ? '在 Android 上找不到导出文件？' : '多次导出怎么选？',
            lines: <String>[
              wbIsAndroid
                  ? '若在 "Android/data" 下看不到导出文件，请先用系统文件管理器把导出文件夹复制到"下载"目录。'
                  : '同一世界不同时间的多次导出可以一起选；放在不同文件夹时按文件夹配对，同一文件夹内按年份配对。',
            ],
          ),
        ],
      ),
    );
  }

  Widget _guideStep(int n, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: WbColors.brand.al(0.16),
              border: Border.all(color: WbColors.brand.al(0.35)),
            ),
            child: Center(
              child: Text(
                '$n',
                style: const TextStyle(color: WbColors.brand, fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(color: WbColors.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(desc, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutCard() {
    return WbCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const WbSectionHeader(title: '口径与声明', icon: Icons.gavel_outlined),
          const SizedBox(height: 10),
          Text(
            '非官方工具，仅读取本地存档；不包含任何游戏资源。报告内容含"推测/未知"标注，以附录口径说明为准。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              WbTag(label: '本地解析', icon: Icons.lock_outline),
              WbTag(label: '不上传数据', icon: Icons.cloud_off_outlined),
              WbTag(label: '自包含 HTML', icon: Icons.html),
            ],
          ),
        ],
      ),
    );
  }
}
