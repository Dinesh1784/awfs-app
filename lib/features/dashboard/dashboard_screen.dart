import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/format.dart';
import '../../core/layout/app_shell.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../users/widgets/user_widgets.dart';
import 'dashboard_data.dart';
import 'member_rows.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final data = ref.watch(dashboardProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(dashboardProvider.future),
      child: ListView(
        padding: EdgeInsets.all(narrow ? 16 : 28),
        children: [
          PageHeader(
            title: 'Dashboard',
            subtitle: dateFmt.format(DateTime.now()),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: () => ref.invalidate(dashboardProvider),
                icon: const Icon(Icons.refresh),
              ),
              FilledButton.icon(
                onPressed: () => context.go('/sales/new'),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New membership'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          data.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(64),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Center(
              child: Column(
                children: [
                  Text(ApiException.from(e).message),
                  TextButton(
                    onPressed: () => ref.invalidate(dashboardProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            data: (d) => _Body(d),
          ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    final cards = [
      StatCard(
        label: 'Active members · ${d.membersWithActiveMembership} with plan',
        value: '${d.activeMembers}',
        icon: Icons.groups_outlined,
        pastel: Pastel.violet,
      ),
      StatCard(
        label: 'Expiring in 7 days',
        value: '${d.expiringCount}',
        icon: Icons.hourglass_bottom,
        pastel: Pastel.amber,
      ),
      StatCard(
        label: 'New this month',
        value: '${d.newMembersThisMonth}',
        icon: Icons.person_add_alt,
        pastel: Pastel.teal,
      ),
      StatCard(
        label: 'Collected this month',
        value: formatPrice(d.thisMonth.collected),
        icon: Icons.savings_outlined,
        pastel: Pastel.green,
      ),
      StatCard(
        label: 'All-time pending · ${d.thisMonth.allTimeUnpaidCount}',
        value: formatPrice(d.thisMonth.allTimePending),
        icon: Icons.error_outline,
        pastel: Pastel.rose,
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final perRow = c.maxWidth > 1100 ? 5 : (c.maxWidth > 650 ? 3 : 2);
        final w = (c.maxWidth - 16 * (perRow - 1)) / perRow;
        final twoCol = c.maxWidth >= 1000;
        final lists = [
          _ExpiringCard(d.expiring, d.expiringCount),
          _LapsedCard(d.lapsed, d.lapsedCount),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [for (final x in cards) SizedBox(width: w, child: x)],
            ),
            const SizedBox(height: 16),
            _ChartCard(d),
            const SizedBox(height: 16),
            if (twoCol)
              // Same height for both cards so the columns line up.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: lists[0]),
                    const SizedBox(width: 16),
                    Expanded(child: lists[1]),
                  ],
                ),
              )
            else ...[
              lists[0],
              const SizedBox(height: 16),
              lists[1],
            ],
          ],
        );
      },
    );
  }
}

class _ChartCard extends ConsumerWidget {
  const _ChartCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now().year;
    final maxY = d.monthly.fold<double>(
      0,
      (m, x) => [m, x.billed, x.collected].reduce((a, b) => a > b ? a : b),
    );
    final top = maxY <= 0 ? 1000.0 : maxY * 1.15;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final billedSum = d.monthly.fold<double>(0, (s, x) => s + x.billed);
    final collectedSum = d.monthly.fold<double>(0, (s, x) => s + x.collected);
    String compact(double v) => v >= 100000
        ? '₹${(v / 100000).toStringAsFixed(v >= 1000000 ? 0 : 1)}L'
        : v >= 1000
        ? '₹${(v / 1000).toStringAsFixed(0)}k'
        : '₹${v.toInt()}';

    return SectionCard(
      title: 'Revenue ${d.year}',
      icon: Icons.bar_chart,
      trailing: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Previous year',
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  ref.read(dashboardYearProvider.notifier).set(d.year - 1),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(
              '${d.year}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            IconButton(
              tooltip: 'Next year',
              visualDensity: VisualDensity.compact,
              onPressed: d.year >= now
                  ? null
                  : () => ref
                        .read(dashboardYearProvider.notifier)
                        .set(d.year + 1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _legend(AppColors.plum, 'Billed ${formatPrice(billedSum)}'),
              _legend(AppColors.rose, 'Collected ${formatPrice(collectedSum)}'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: narrow ? 220 : 280,
            child: BarChart(
              BarChartData(
                maxY: top,
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: top / 4,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: AppColors.border, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: !narrow,
                      reservedSize: 48,
                      interval: top / 4,
                      getTitlesWidget: (v, meta) => v == meta.max
                          ? const SizedBox.shrink()
                          : Text(
                              compact(v),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (v, meta) => Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          narrow ? _months[v.toInt()][0] : _months[v.toInt()],
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.textPrimary,
                    getTooltipItem: (g, _, rod, i) => BarTooltipItem(
                      '${_months[g.x]} ${i == 0 ? 'billed' : 'collected'}\n${formatPrice(rod.toY)}',
                      const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                barGroups: [
                  for (final m in d.monthly)
                    BarChartGroupData(
                      x: m.month - 1,
                      barsSpace: 3,
                      barRods: [
                        BarChartRodData(
                          toY: m.billed,
                          width: narrow ? 6 : 12,
                          color: AppColors.plum,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                        BarChartRodData(
                          toY: m.collected,
                          width: narrow ? 6 : 12,
                          color: AppColors.rose,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(Color c, String t) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 280),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            t,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
        ),
      ],
    ),
  );
}

class _ExpiringCard extends StatelessWidget {
  const _ExpiringCard(this.rows, this.count);
  final List<ExpiringRow> rows;
  final int count;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Expiring soon · $count',
      icon: Icons.hourglass_bottom,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.isEmpty)
            const Text(
              'No memberships end in the next 7 days.',
              style: TextStyle(color: AppColors.textMuted),
            )
          else
            for (final r in rows) ExpiringTile(r),
          if (count > 0)
            ViewAllFooter(
              label: 'View all ($count)',
              onTap: () => context.go('/members/expiring'),
            ),
        ],
      ),
    );
  }
}

class _LapsedCard extends StatelessWidget {
  const _LapsedCard(this.rows, this.count);
  final List<LapsedRow> rows;
  final int count;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Lapsed (last 60 days) · $count',
      icon: Icons.person_off_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.isEmpty)
            const Text(
              'No lapsed members.',
              style: TextStyle(color: AppColors.textMuted),
            )
          else
            for (final r in rows) LapsedTile(r),
          if (count > 0)
            ViewAllFooter(
              label: 'View all ($count)',
              onTap: () => context.go('/members/lapsed'),
            ),
        ],
      ),
    );
  }
}
