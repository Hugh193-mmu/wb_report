import 'package:wb_model/wb_model.dart';

/// 报告页头的速览指标（桌面端与 CLI 共用）。
List<({String label, String value})> reportHighlights(WorldSnapshot s) {
  final nations = s.kingdoms.length;
  final cities = s.cities.length;
  final wars = s.wars.length;
  final ongoing = s.ongoingWars().length;
  return <({String label, String value})>[
    (label: '国家', value: '$nations'),
    (label: '人口', value: '${s.population}'),
    (label: '城市', value: '$cities'),
    (label: '战争', value: ongoing > 0 ? '$wars（进行中 $ongoing）' : '$wars'),
  ];
}
