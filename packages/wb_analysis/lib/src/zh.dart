/// 中文字典：把存档 / 模组里的英文枚举键翻译成中文。
///
/// 覆盖：事件日志 asset_id、生态/地形 token、政体（vd_ruler_*）、国体（vd_gov_*）、
/// 账本类型（vd_ledger_*）、政策（vd_pol_*）、战争类型、君主结局。
/// 未收录的键做"去前缀 + 下划线转空格"兜底，并保留原键便于核对，不猜测语义。
class Zh {
  Zh._();

  // ───────────── 事件日志（WorldLogMessage.asset_id） ─────────────
  static const Map<String, String> events = {
    // 原版
    'kingdom_new': '新国家建立',
    'kingdom_destroyed': '国家灭亡',
    'kingdom_shattered': '国家崩溃分裂',
    'kingdom_royal_clan_new': '新王室氏族',
    'kingdom_royal_clan_changed': '王室氏族更替',
    'kingdom_royal_clan_dead': '王室氏族断绝',
    'king_new': '新君即位',
    'king_dead': '君主去世',
    'king_killed': '君主被杀',
    'king_left': '君主离位',
    'king_fled_capital': '君主逃离首都',
    'city_new': '新城建立',
    'city_destroyed': '城市毁灭',
    'diplomacy_war_started': '战争爆发',
    'diplomacy_war_ended': '战争结束',
    'alliance_new': '同盟成立',
    'alliance_dissolved': '同盟解散',
    'disaster_meteorite': '陨石灾难',
    'disaster_earthquake': '地震',
    'disaster_heatwave': '热浪',
    'disaster_alien_invasion': '外星入侵',
    'disaster_evil_mage': '邪恶法师',
    'disaster_tumor': '肿瘤瘟疫',
    // 模组 vd_*（政体/朝代/内政）
    'vd_log_policy': '颁布政策',
    'vd_log_elected': '当选',
    'vd_log_reelected': '连任',
    'vd_log_enthroned': '登基',
    'vd_log_usurped': '篡位',
    'vd_log_inherited': '继承王位',
    'vd_log_inherited_empire': '继承帝国',
    'vd_log_republic_founded': '共和国成立',
    'vd_log_works': '兴办工程',
    'vd_log_reform_began': '开始改革',
    'vd_log_reform_done': '改革完成',
    'vd_log_reform_failed': '改革失败',
    'vd_log_war_declared': '宣战',
    'vd_log_war_peace': '战争议和',
    'vd_log_peace_white': '白和（恢复原状）',
    'vd_log_peace_reparations': '赔款和约',
    'vd_log_peace_cession': '割地和约',
    'vd_log_feudal': '分封',
    'vd_log_appanage': '赐封领地',
    'vd_log_tribute': '纳贡',
    'vd_log_bloc_formed': '集团成立',
    'vd_log_bloc_dissolved': '集团解散',
    'vd_log_bloc_merged': '集团合并',
    'vd_log_mutiny_began': '兵变开始',
    'vd_log_mutiny_unrest': '兵变动荡',
    'vd_log_mutiny_calmed': '兵变平息',
    'vd_log_mutiny_crushed': '兵变被镇压',
    'vd_log_mutiny_scattered': '兵变溃散',
    'vd_log_mutiny_looted': '兵变劫掠',
    'vd_log_vassal_revolt': '附庸叛乱',
    'vd_log_vassal_freed': '附庸独立',
    'vd_log_vassal_broke': '附庸解约',
    'vd_log_vassal_crushed': '附庸被镇压',
    'vd_log_vacancy_began': '王位空悬',
    'vd_log_regency_regent': '摄政就任',
    'vd_log_regency_minister': '辅政大臣',
    'vd_log_regency_usurped': '摄政篡位',
    'vd_log_regency_returned': '还政于王',
    'vd_log_capitulated': '投降',
    'vd_log_direct_rule': '直接统治',
    'vd_log_hereditary_lost': '世袭终结',
    'vd_log_hereditary_province': '世袭行省',
    'vd_log_strife_began': '内乱开始',
    'vd_log_strife_dominant': '内乱一方坐大',
    'vd_log_great_rebellion': '大叛乱',
    'vd_log_charter': '颁布宪章',
    'vd_log_province': '设省',
    'vd_log_province_lost': '失省',
    'vd_log_capital_moved': '迁都',
    'vd_log_civil_rebel': '民众叛乱',
    'vd_log_civil_war': '内战',
    'vd_log_dissolved': '解散',
    'vd_log_reconvened': '重新召集',
    'vd_log_restored': '复辟',
    'vd_log_plot_war': '密谋挑起战争',
    // 模组 sp_*（谥号）
    'sp_log_posthumous': '追赠谥号',
  };

  static String event(String key) => events[key] ?? _fallback(key, const ['vd_log_', 'sp_log_']);

  // ───────────── 生态 / 地形 ─────────────
  static const Map<String, String> _biome = {
    'deep_ocean': '深海',
    'close_ocean': '近海',
    'shallow_waters': '浅水',
    'pit_shallow_waters': '洼地浅水',
    'sand': '沙地',
    'soil': '土地',
    'soil_low': '低地',
    'soil_high': '高地',
    'hills': '丘陵',
    'mountains': '山地',
    'summit': '山顶',
    'road': '道路',
    'field': '农田',
    'wasteland': '荒地',
    'grass': '草原',
    'savanna': '稀树草原',
    'jungle': '丛林',
    'mushroom': '蘑菇地',
    'enchanted': '魔法森林',
    'corrupted': '腐化地',
    'permafrost': '永冻土',
    'flower': '花田',
    'crystal': '水晶地',
    'rocklands': '岩地',
    'desert': '沙漠',
    'lemon': '柠檬林',
    'birch': '白桦林',
    'maple': '枫木林',
    'garlic': '蒜地',
    'snow': '雪地',
    'snow_hills': '雪丘',
    'snow_summit': '雪峰',
  };

  /// 单个地形 token（如 `grass_high`、`savanna_low`、`maple`）→ 中文。
  static String token(String t) {
    final k = t.toLowerCase();
    if (_biome[k] != null) return _biome[k]!;
    final low = k.endsWith('_low') || k.endsWith('_high');
    if (low) {
      final base = k.substring(0, k.length - 5);
      final hit = _biome[base];
      if (hit != null) return hit;
    }
    final under = k.split('_');
    for (var i = under.length; i >= 1; i--) {
      final hit = _biome[under.take(i).join('_')];
      if (hit != null) return hit + (i < under.length ? '（${under.skip(i).join(' ')}）' : '');
    }
    return t;
  }

  /// 地形表条目（tileMap，如 `soil_high:maple_low`）→ "高地：枫木林"。
  static String tile(String raw) {
    final parts = raw.split(':');
    final head = token(parts.first);
    if (parts.length == 1) return head;
    return '$head：${parts.skip(1).map(token).join('·')}';
  }

  /// 城市生态构成 `grass:0.67;savanna:0.16` → 按占比降序的中文串。
  static String eco(Iterable<MapEntry<String, double>> entries) {
    final list = entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return list.map((e) => '${token(e.key)}${(e.value * 100).round()}%').join(' ');
  }

  // ───────────── 政体 / 国体 ─────────────
  static const Map<String, String> _gov = {
    'vd_ruler_king': '国王',
    'vd_ruler_emperor': '皇帝',
    'vd_ruler_queen': '女王',
    'vd_ruler_prince': '亲王',
    'vd_ruler_duke': '公爵',
    'vd_ruler_governor': '总督',
    'vd_ruler_protector': '护国公',
    'vd_ruler_consul': '执政官',
    'vd_ruler_regent': '摄政',
    'vd_regime_patrimonial_republic_ruler': '共和执政官',
    'vd_gov_kingdom': '王国',
    'vd_gov_empire': '帝国',
    'vd_gov_republic': '共和国',
    'vd_gov_duchy': '公国',
    'vd_gov_protectorate': '护国公领',
  };

  static String gov(String? key) {
    if (key == null || key.isEmpty) return '—';
    final v = key.toString();
    return _gov[v] ?? _fallback(v, const ['vd_ruler_', 'vd_regime_', 'vd_gov_']);
  }

  // ───────────── 账本 / 政策 ─────────────
  static const Map<String, String> _ledger = {
    'vd_ledger_tax': '税收',
    'vd_ledger_vassal_joined': '附庸加入',
    'vd_ledger_vassal_left': '附庸离去',
    'vd_ledger_works': '工程',
    'vd_ledger_guard_paid': '卫队发饷',
    'vd_ledger_guard_unpaid': '卫队欠饷',
    'vd_ledger_became_vassal': '沦为附庸',
    'vd_ledger_plot': '密谋',
    'vd_ledger_reparations': '索取赔款',
    'vd_ledger_reparations_paid': '支付赔款',
    'vd_ledger_left_lord': '脱离宗主',
  };

  static const Map<String, String> _pol = {
    'tax': '税制',
    'war': '战争',
    'migration': '移民',
    'customs': '关税',
    'arms': '军备',
    'navy': '水师',
    'territory': '疆域',
    'form': '政体',
    'vassal_tax': '附庸税',
  };

  /// 政策键 `vd_pol_tax_1` / `vd_pol_form=1@197` 里的 `vd_pol_form` → "税制·1"。
  static String? policy(String raw) {
    final m = RegExp(r'^vd_pol_([a-z_]+)(?:_(\d+))?$').firstMatch(raw);
    if (m == null) return null;
    final name = _pol[m.group(1)] ?? m.group(1)!.replaceAll('_', ' ');
    final v = m.group(2);
    return v == null ? name : '$name·$v';
  }

  static String ledger(String key) {
    final p = policy(key);
    if (p != null) return p;
    return _ledger[key] ?? _fallback(key, const ['vd_ledger_']);
  }

  // ───────────── 战争 / 君主 ─────────────
  static const Map<String, String> _warType = {
    'rebellion': '叛乱战争',
    'whisper_of_war': '边境摩擦',
    'civil_war': '内战',
    'independence': '独立战争',
  };

  static String warType(String? key) => key == null || key.isEmpty ? '常规战争' : (_warType[key] ?? _fallback(key, const []));

  static const Map<String, String> _fate = {
    'died': '善终',
    'slain': '战死/被杀',
    'abdicated': '退位',
    'deposed': '被废',
  };

  static String fate(String? key) {
    if (key == null || key.isEmpty) return '在位/未知';
    return _fate[key] ?? key;
  }

  /// 死因（mapStats.deaths_*）。
  static const Map<String, String> _death = {
    'weapon': '刀兵', 'age': '寿终', 'hunger': '饥饿', 'eaten': '被吃', 'fire': '火',
    'explosion': '爆炸', 'gravity': '坠落', 'drowning': '溺水', 'water': '水淹',
    'divine': '神罚', 'plague': '瘟疫', 'poison': '中毒', 'infection': '感染', 'tumor': '肿瘤',
    'acid': '酸蚀', 'other': '其他', 'unknown': '未知',
  };

  static String death(String? key) {
    if (key == null || key.isEmpty) return '未知';
    return _death[key] ?? _fallback(key, const []);
  }

  /// 职业（actor.profession）。
  static const Map<int, String> _profession = {0: '婴儿', 1: '其他', 2: '平民', 3: '国王', 4: '城主', 5: '士兵', 6: '队长', 7: '领袖'};

  static String profession(Object? v) => v is int ? (_profession[v] ?? '职业$v') : '—';

  /// 物种（subspecies.species_id / asset_id）。
  static const Map<String, String> _species = {
    'human': '人类', 'elf': '精灵', 'dwarf': '矮人', 'orc': '兽人', 'goblin': '哥布林',
    'sheep': '羊', 'wolf': '狼', 'cat': '猫', 'rat': '鼠', 'fox': '狐', 'bear': '熊',
    'beetle': '甲虫', 'rabbit': '兔', 'chicken': '鸡', 'crab': '蟹', 'ostrich': '鸵鸟',
    'buffalo': '野牛', 'raccoon': '浣熊', 'rhino': '犀牛', 'fly': '蝇', 'grasshopper': '蝗',
  };

  static String species(Object? v) {
    if (v == null) return '—';
    final s = v.toString();
    return _species[s] ?? _fallback(s, const []);
  }

  /// 四维属性（custom_data_float.warfare 等，1–5 左右；缺失为 —）。
  static String stat(num? v) => v == null ? '—' : (v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1));

  /// 兜底：去前缀、下划线转空格，并附原键。
  static String _fallback(String key, List<String> prefixes) {
    var k = key;
    for (final p in prefixes) {
      if (k.startsWith(p)) {
        k = k.substring(p.length);
        break;
      }
    }
    final pretty = k.replaceAll('_', ' ');
    return k == key && prefixes.isEmpty ? key : '$pretty（$key）';
  }
}
