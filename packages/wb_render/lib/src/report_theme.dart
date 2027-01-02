/// 报告页主题（HTML 报告内联样式，桌面端 / 手机端 / 命令行共用）。
///
/// 这份 CSS 是导出报告的唯一事实来源：
///  - 深浅两套变量分别定义在 [_dark] / [_light]，其余样式只引用变量；
///  - 默认深色（生成时在 <html data-wb-theme="dark"> 上写死）；
///  - 页面右下角浮动按钮在 深色 → 浅色 → 跟随系统 之间循环，并记忆到 localStorage；
///  - 自定义配色：改这两个表即可，或运行 `cd apps/cli && dart run bin/export_theme.dart`
///    导出 docs/preview/report_theme.css 做预览（在 apps/cli 下运行）。
library;

const Map<String, String> _light = {
  'wb-bg': '#eef1f7',
  'wb-surface': '#ffffff',
  'wb-surface-2': '#f7f9fc',
  'wb-line': '#e3e9f3',
  'wb-line-soft': '#eef1f7',
  'wb-text': '#0f172a',
  'wb-text-2': '#4b5a70',
  'wb-text-3': '#8b9ab0',
  'wb-brand': '#3b6ff5',
  'wb-brand-2': '#7c5cff',
  'wb-brand-soft': '#eef3ff',
  'wb-brand-line': '#d5e1ff',
  'wb-ok': '#0d9a6c',
  'wb-warn': '#c2740a',
  'wb-danger': '#dc2626',
  'wb-info': '#0284c7',
  'wb-nav-bg': 'rgba(238,241,247,.82)',
  'wb-stripe': 'rgba(15,23,42,.025)',
  'wb-hero-1': '#3b6ff5',
  'wb-hero-2': '#7c5cff',
  'wb-glow-1': 'rgba(59,111,245,.20)',
  'wb-glow-2': 'rgba(124,92,255,.16)',
  'wb-shadow': '0 1px 2px rgba(15,23,42,.05),0 16px 32px -22px rgba(15,23,42,.35)',
  'wb-radius': '18px',
  'wb-chart-bg': 'rgba(255,255,255,.55)',
};

const Map<String, String> _dark = {
  'wb-bg': '#080b11',
  'wb-surface': '#111823',
  'wb-surface-2': '#18202c',
  'wb-line': '#243043',
  'wb-line-soft': '#1b2431',
  'wb-text': '#e9eef6',
  'wb-text-2': '#9aa8bd',
  'wb-text-3': '#66758c',
  'wb-brand': '#5b8cff',
  'wb-brand-2': '#9b7cff',
  'wb-brand-soft': '#152033',
  'wb-brand-line': '#2a3b5c',
  'wb-ok': '#34d399',
  'wb-warn': '#fbbf24',
  'wb-danger': '#f87171',
  'wb-info': '#38bdf8',
  'wb-nav-bg': 'rgba(8,11,17,.78)',
  'wb-stripe': 'rgba(255,255,255,.028)',
  'wb-hero-1': '#3d6ff3',
  'wb-hero-2': '#8b5cf6',
  'wb-glow-1': 'rgba(91,140,255,.22)',
  'wb-glow-2': 'rgba(155,124,255,.18)',
  'wb-shadow': '0 1px 2px rgba(0,0,0,.5),0 20px 44px -26px rgba(0,0,0,.9)',
  'wb-radius': '18px',
  'wb-chart-bg': 'rgba(8,11,17,.45)',
};

String _vars(Map<String, String> m, {required bool dark}) =>
    (m.entries.map((e) => '--${e.key}:${e.value}').join(';')) + ';color-scheme:${dark ? 'dark' : 'light'}';

/// 主题切换按钮 + 脚本（无外部依赖，自包含）。
const String _toggle = '''
<button id="wb-theme-toggle" type="button" title="切换报告主题（深色 / 浅色 / 跟随系统）" aria-label="切换报告主题">深色</button>
<script>
(function(){
  var r=document.documentElement,t=document.getElementById('wb-theme-toggle'),k='wb-report-theme';
  var names={dark:'深色',light:'浅色',auto:'跟随系统'};
  function cur(){return r.getAttribute('data-wb-theme')||'auto';}
  function sync(){t.textContent=names[cur()];}
  try{
    var s=localStorage.getItem(k);
    if(s==='dark'||s==='light'){r.setAttribute('data-wb-theme',s);}
    else if(s==='auto'){r.removeAttribute('data-wb-theme');}
  }catch(e){}
  sync();
  t.addEventListener('click',function(){
    var n=cur()==='dark'?'light':(cur()==='light'?'auto':'dark');
    if(n==='auto'){r.removeAttribute('data-wb-theme');}else{r.setAttribute('data-wb-theme',n);}
    try{localStorage.setItem(k,n);}catch(e){}
    sync();
  });
})();
</script>''';

/// 报告页主题 CSS（含深浅变量、页面样式、浮动切换按钮样式）。
String get reportThemeCss => '''
*,*::before,*::after{box-sizing:border-box}
/* 跟随系统（无 data-wb-theme 属性时生效） */
:root{${_vars(_light, dark: false)}}
@media (prefers-color-scheme:dark){:root{${_vars(_dark, dark: true)}}}
/* 显式指定（生成参数 / 页面按钮），优先级高于跟随系统 */
:root[data-wb-theme="light"]{${_vars(_light, dark: false)}}
:root[data-wb-theme="dark"]{${_vars(_dark, dark: true)}}
body{margin:0;background:var(--wb-bg);color:var(--wb-text);line-height:1.65;font-family:system-ui,-apple-system,"Noto Sans CJK SC","Microsoft YaHei",sans-serif;-webkit-text-size-adjust:100%}
body::before{content:"";position:fixed;inset:0;z-index:0;pointer-events:none;background:radial-gradient(1100px 560px at 8% -12%,var(--wb-glow-1),transparent 62%),radial-gradient(900px 520px at 102% -4%,var(--wb-glow-2),transparent 58%)}
.wrap{position:relative;z-index:1;max-width:1080px;margin:0 auto;padding:26px 16px 60px}
.hero{position:relative;overflow:hidden;padding:30px 28px 24px;border-radius:22px;color:#fff;background:linear-gradient(135deg,var(--wb-hero-1) 0%,var(--wb-hero-2) 100%);box-shadow:0 22px 48px -26px rgba(59,111,245,.95)}
.hero::after{content:"";position:absolute;right:-70px;top:-90px;width:340px;height:340px;border-radius:50%;background:rgba(255,255,255,.13);pointer-events:none}
.hero-badge{display:inline-flex;align-items:center;gap:7px;font-size:11px;letter-spacing:.12em;text-transform:uppercase;padding:5px 11px;border-radius:999px;background:rgba(255,255,255,.16);border:1px solid rgba(255,255,255,.24)}
.hero h1{margin:14px 0 8px;font-size:clamp(24px,4.2vw,34px);line-height:1.2;font-weight:700;letter-spacing:-.02em}
.hero-meta{display:flex;flex-wrap:wrap;gap:6px 18px;font-size:13px;color:rgba(255,255,255,.82)}
.kpis{display:grid;grid-template-columns:repeat(auto-fit,minmax(148px,1fr));gap:10px;margin-top:20px}
.kpi{padding:12px 14px;border-radius:14px;background:rgba(255,255,255,.15);border:1px solid rgba(255,255,255,.2)}
.kpi-label{font-size:12px;color:rgba(255,255,255,.78)}
.kpi-value{margin-top:2px;font-size:22px;font-weight:700;letter-spacing:-.01em}
nav{position:sticky;top:0;z-index:9;display:flex;flex-wrap:wrap;gap:8px;margin:20px 0 6px;padding:12px 0;background:var(--wb-nav-bg);backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px)}
nav a{display:inline-flex;align-items:center;gap:7px;font-size:13px;text-decoration:none;color:var(--wb-text-2);padding:6px 12px;border-radius:999px;background:var(--wb-surface);border:1px solid var(--wb-line);transition:transform .15s ease,border-color .15s ease,color .15s ease}
nav a:hover{transform:translateY(-1px);color:var(--wb-brand);border-color:var(--wb-brand-line)}
.nav-index{font-size:11px;font-weight:700;color:var(--wb-brand)}
section{background:var(--wb-surface);border:1px solid var(--wb-line);border-radius:var(--wb-radius);padding:22px 24px;margin:16px 0;box-shadow:var(--wb-shadow)}
h2{display:flex;align-items:center;gap:10px;margin:0 0 14px;font-size:20px;font-weight:700;letter-spacing:-.01em}
.sec-index{display:inline-flex;align-items:center;justify-content:center;min-width:28px;height:26px;padding:0 8px;border-radius:9px;font-size:12px;font-weight:700;color:var(--wb-brand);background:var(--wb-brand-soft);border:1px solid var(--wb-brand-line)}
h3{display:flex;align-items:center;gap:8px;margin:24px 0 10px;font-size:16px;font-weight:600}
h3::before{content:"";width:6px;height:6px;border-radius:2px;background:var(--wb-brand);flex:none}
p{margin:8px 0;font-size:14px;color:var(--wb-text)}
b{color:var(--wb-text);font-weight:600}
.tablewrap{border:1px solid var(--wb-line);border-radius:14px;overflow:auto;background:var(--wb-surface)}
table{border-collapse:separate;border-spacing:0;width:100%;font-size:13px;white-space:nowrap}
th,td{padding:9px 12px;text-align:left;border-bottom:1px solid var(--wb-line-soft)}
th{position:sticky;top:0;z-index:1;background:var(--wb-surface-2);color:var(--wb-text-2);font-weight:600}
tbody tr:last-child td{border-bottom:none}
tbody tr:nth-child(even) td{background:var(--wb-stripe)}
td:first-child{font-weight:600}
.note{margin:8px 0 0;font-size:12px;color:var(--wb-text-3)}
.callout{display:block;margin:12px 0;padding:12px 14px;border-radius:12px;border:1px solid var(--wb-line);border-left:3px solid var(--wb-info);background:var(--wb-brand-soft);font-size:13px;color:var(--wb-text-2)}
.callout.warn{border-left-color:var(--wb-warn);background:rgba(194,116,10,.08)}
.callout.note{border-left-color:var(--wb-text-3);background:var(--wb-surface-2)}
.chart{margin:14px 0 18px;padding:14px 14px 10px;border:1px solid var(--wb-line);border-radius:14px;background:var(--wb-chart-bg)}
.chart svg{display:block;width:100%;height:auto}
footer{margin-top:26px;padding:18px;text-align:center;font-size:12px;color:var(--wb-text-3);border-top:1px solid var(--wb-line)}
#wb-theme-toggle{position:fixed;right:16px;bottom:18px;z-index:20;padding:8px 14px;border-radius:999px;font:600 12px/1.2 system-ui,-apple-system,"Noto Sans CJK SC","Microsoft YaHei",sans-serif;color:var(--wb-text);background:var(--wb-surface);border:1px solid var(--wb-brand-line);box-shadow:var(--wb-shadow);cursor:pointer;opacity:.92}
#wb-theme-toggle:hover{opacity:1;border-color:var(--wb-brand)}
@media(max-width:640px){
  .wrap{padding:16px 12px 40px}
  .hero{padding:22px 18px 18px;border-radius:18px}
  section{padding:18px 16px;border-radius:16px}
  h2{font-size:17px}.kpi-value{font-size:19px}
  nav{gap:6px}
  #wb-theme-toggle{right:12px;bottom:12px}
}
@media print{
  :root,:root[data-wb-theme="light"],:root[data-wb-theme="dark"]{${_vars(_light, dark: false)}}
  body::before{display:none}
  section{box-shadow:none;break-inside:avoid}
  nav,#wb-theme-toggle{display:none}
}''';

/// 报告默认主题 + 页面内浮动切换按钮（由 HtmlRender 写入 <body> 末尾）。
const String reportThemeToggle = _toggle;

/// 生成 <html> 起始标签：[theme] 取 dark / light / auto 之一。
String reportHtmlOpen(String lang, String theme) {
  final t = theme == 'light' || theme == 'auto' ? theme : 'dark';
  final attr = t == 'auto' ? '' : ' data-wb-theme="$t"';
  return '<!doctype html><html lang="$lang"$attr>';
}
