import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wb_decoder/wb_decoder.dart';

import 'report_service.dart';

/// 一键式 UI：选存档 → 生成报告 → 打开/分享。
/// 同一套代码：Windows 桌面版 + Android 手机版（CI 分别构建）。
void main() {
  if (_isAndroid) {
    // Android 上 sqlite3 需要在使用前打开随 APK 打包的 libsqlite3.so
    sqlite3_flutter_libs.applyWorkaroundToOpenSqliteOnAndroid();
  }
  runApp(const WbReportApp());
}

bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

class WbReportApp extends StatelessWidget {
  const WbReportApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WorldBox 存档报告',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1F4E79),
        // Windows 用微软雅黑；Android 用系统默认中文字体
        fontFamily: _isAndroid ? null : 'Microsoft YaHei',
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _paths = <String>[];
  final _log = <String>[];
  List<SaveBundle> _bundles = [];
  List<GenerateResult> _results = [];
  bool _busy = false;
  String? _outRoot;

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
    final bundles = await ReportService.resolve(_paths);
    setState(() => _bundles = bundles);
    _say('已识别 ${bundles.length} 个存档：${bundles.map((b) => b.label).join('、')}');
  }

  Future<void> _generate() async {
    if (_bundles.isEmpty) return;
    setState(() => _busy = true);
    _say('开始生成…');
    final root = _outRoot ??= '${(await getApplicationDocumentsDirectory()).path}${Platform.pathSeparator}reports';
    final results = await ReportService.generate(_bundles, root);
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
    if (_isAndroid) {
      final res = await OpenFilex.open(r.htmlPath!, type: 'text/html');
      if (res.type != ResultType.done) _say('无法打开报告：${res.message}');
      return;
    }
    final uri = Uri.file(r.htmlPath!);
    if (!await launchUrl(uri)) _say('无法打开 ${r.htmlPath}');
  }

  Future<void> _share(GenerateResult r) => Share.shareXFiles([XFile(r.htmlPath!)], text: '世界报告 · ${r.year} 年');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WorldBox 存档报告'), centerTitle: false),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('一键生成世界报告', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                        _isAndroid
                            ? '在文件选择器里进入 WorldBox 导出目录，把同一次导出的 map.wbox（或 .wbax）和 map_stats.s3db 一起选中（可多选、可含 map.meta、chronicle.dat、preview.png）。同一世界的多次导出可以一起选，软件会按年份自动配对，生成可用浏览器打开的 HTML 报告。'
                                '提示：若在"Android/data"下找不到导出文件，请先用系统文件管理器把导出文件夹复制到"下载"目录。',
                        style: Theme.of(context).textTheme.bodySmall),
                  if (!_isAndroid)
                    Text('把存档导出的 *_map.wbox（或 .wbax）与 *_map_stats.s3db 一起选入（可含 map.meta、chronicle.dat）。软件会按导出时间自动配对，解码后输出可在手机和电脑打开的 HTML 报告。',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 12),
                    Wrap(spacing: 10, runSpacing: 8, children: [
                      FilledButton.icon(onPressed: _busy ? null : _pickFiles, icon: const Icon(Icons.folder_open), label: const Text('选择存档文件')),
                      // Android 的系统文件选择器只能返回单个文件，不提供"选文件夹"
                      if (!_isAndroid) OutlinedButton.icon(onPressed: _busy ? null : _pickDir, icon: const Icon(Icons.folder_shared_outlined), label: const Text('选择文件夹')),
                    ]),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _busy || _bundles.isEmpty ? null : _generate,
                      style: FilledButton.styleFrom(padding: const EdgeInsets.all(16), textStyle: const TextStyle(fontSize: 16)),
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.auto_awesome),
                      label: Text(_busy ? '正在解码并生成…' : '生成报告（${_bundles.length} 个存档）'),
                    ),
                  ]),
                ),
              ),
              for (final r in _results)
                Card(
                  margin: const EdgeInsets.only(top: 10),
                  child: ListTile(
                    leading: Icon(r.ok ? Icons.check_circle : Icons.error, color: r.ok ? Colors.green : Colors.red),
                    title: Text('${r.label}${r.ok ? '  ·  ${r.year} 年 · 人口 ${r.population}' : '  ·  失败'}'),
                    subtitle: Text(r.ok ? '耗时 ${r.ms} ms' : (r.error ?? '').split('\n').first),
                    trailing: r.ok
                        ? Wrap(spacing: 4, children: [
                            IconButton(tooltip: '打开报告', icon: const Icon(Icons.open_in_new), onPressed: () => _open(r)),
                            IconButton(tooltip: '分享 HTML', icon: const Icon(Icons.share), onPressed: () => _share(r)),
                          ])
                        : null,
                  ),
                ),
              const SizedBox(height: 12),
              Text('日志', style: Theme.of(context).textTheme.titleSmall),
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(8)),
                child: SelectableText(_log.isEmpty ? '（空）' : _log.join('\n'), style: const TextStyle(fontFamily: 'Consolas', fontSize: 12)),
              ),
              const SizedBox(height: 8),
              const Text('非官方工具，仅读取本地存档；不包含任何游戏资源。报告内容含"推测/未知"标注，以附录口径说明为准。', style: TextStyle(fontSize: 11, color: Colors.grey)),
            ]),
          ),
        ),
      ),
    );
  }
}
