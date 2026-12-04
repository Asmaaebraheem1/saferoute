class WeeklyReport {
  const WeeklyReport({
    required this.periodStart,
    required this.periodEnd,
    required this.weekCollisions,
    required this.byDay,
    required this.tips,
    this.busiestAreaName,
    this.busiestAreaCollisions,
    this.worstCellRisk,
    this.worstCellId,
  });

  final String periodStart;
  final String periodEnd;
  final int weekCollisions;
  final List<int> byDay;
  final List<String> tips;
  final String? busiestAreaName;
  final int? busiestAreaCollisions;
  final double? worstCellRisk;
  final String? worstCellId;

  int get peakDay {
    if (byDay.length != 7) return 1;
    var index = 0;
    for (var i = 1; i < 7; i++) {
      if (byDay[i] > byDay[index]) index = i;
    }
    return index + 1;
  }

  factory WeeklyReport.fromJson(Map<String, dynamic> json) {
    final days = ((json['by_day'] as List?) ?? const [])
        .map((item) => ((item as Map)['collisions'] as num?)?.toInt() ?? 0)
        .toList();
    final busiest = (json['busiest_area'] as Map?)?.cast<String, dynamic>();
    final worst = (json['worst_cell'] as Map?)?.cast<String, dynamic>();
    return WeeklyReport(
      periodStart: json['period_start'] as String? ?? '',
      periodEnd: json['period_end'] as String? ?? '',
      weekCollisions: (json['week_collisions'] as num?)?.toInt() ?? 0,
      byDay: days,
      tips: ((json['tips'] as List?) ?? const [])
          .map((item) => item.toString())
          .toList(),
      busiestAreaName: busiest?['name'] as String?,
      busiestAreaCollisions: (busiest?['collisions'] as num?)?.toInt(),
      worstCellRisk: (worst?['risk_index'] as num?)?.toDouble(),
      worstCellId: worst?['cell_id'] as String?,
    );
  }
}
