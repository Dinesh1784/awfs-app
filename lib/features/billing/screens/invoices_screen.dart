import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_client.dart';
import '../../../core/debouncer.dart';
import '../../../core/widgets/common.dart';
import '../data/billing_repository.dart';
import '../../../core/format.dart';
import '../../../core/layout/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../users/widgets/user_widgets.dart';
import '../models/billing.dart';
import '../providers/billing_providers.dart';
import '../widgets/billing_widgets.dart';

class InvoicesScreen extends ConsumerStatefulWidget {
  const InvoicesScreen({super.key});

  @override
  ConsumerState<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends ConsumerState<InvoicesScreen> {
  final _search = TextEditingController();
  final _debounce = Debouncer();

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(invoicesQueryProvider).text;
  }

  @override
  void dispose() {
    _debounce.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _export(InvoicesQuery q) async {
    final url = BillingRepository.exportUrl(
      q: q.text,
      paid: q.paid,
      cancelled: q.cancelled,
      period: q.period,
    );
    final ok = await launchUrl(url, webOnlyWindowName: '_self');
    if (!ok && mounted) {
      showSnack(context, 'Could not start the download', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final q = ref.watch(invoicesQueryProvider);
    final n = ref.read(invoicesQueryProvider.notifier);
    final stats = ref.watch(invoiceStatsProvider);
    String v(String Function(InvoiceStats s) f) =>
        stats.when(data: f, loading: () => '–', error: (_, _) => '!');

    return ListView(
      padding: EdgeInsets.all(narrow ? 16 : 28),
      children: [
        PageHeader(
          title: 'Invoices',
          subtitle: 'Memberships sold and payments',
          actions: [
            FilledButton.icon(
              onPressed: () => context.go('/sales/new'),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New membership'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _PeriodBar(query: q, onExport: () => _export(q)),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final perRow = c.maxWidth > 1100 ? 5 : (c.maxWidth > 650 ? 3 : 2);
            final w = (c.maxWidth - 16 * (perRow - 1)) / perRow;
            final cards = [
              StatCard(
                label: 'Invoices',
                value: v((s) => '${s.invoices}'),
                icon: Icons.receipt_long_outlined,
                pastel: Pastel.violet,
              ),
              StatCard(
                label: 'Billed',
                value: v((s) => formatPrice(s.billed)),
                icon: Icons.request_quote_outlined,
                pastel: Pastel.teal,
              ),
              StatCard(
                label: 'Collected',
                value: v((s) => formatPrice(s.collected)),
                icon: Icons.savings_outlined,
                pastel: Pastel.green,
              ),
              StatCard(
                label: 'Pending (period)',
                value: v((s) => formatPrice(s.pending)),
                icon: Icons.schedule,
                pastel: Pastel.amber,
              ),
              StatCard(
                label: v((s) => 'All-time pending · ${s.allTimeUnpaidCount}'),
                value: v((s) => formatPrice(s.allTimePending)),
                icon: Icons.error_outline,
                pastel: Pastel.rose,
              ),
            ];
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [for (final x in cards) SizedBox(width: w, child: x)],
            );
          },
        ),
        const SizedBox(height: 24),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TextField(
                        controller: _search,
                        decoration: const InputDecoration(
                          hintText: 'Invoice no, member code, name or mobile',
                          prefixIcon: Icon(Icons.search, size: 20),
                          fillColor: AppColors.background,
                        ),
                        onChanged: (t) =>
                            _debounce.run(t, (v) => n.set(text: v)),
                      ),
                    ),
                    for (final e in {
                      null: 'All',
                      false: 'Unpaid',
                      true: 'Paid',
                    }.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: q.paid == e.key,
                        onSelected: (_) => n.set(paid: () => e.key),
                      ),
                    FilterChip(
                      label: const Text('Show cancelled'),
                      selected: q.cancelled == null,
                      onSelected: (s) =>
                          n.set(cancelled: () => s ? null : false),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              const _InvoiceList(),
            ],
          ),
        ),
      ],
    );
  }
}

class _InvoiceList extends ConsumerWidget {
  const _InvoiceList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(invoicesPageProvider)
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(48),
            child: Center(child: Text(ApiException.from(e).message)),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(48),
                child: Center(
                  child: Text(
                    'No invoices',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              );
            }
            final n = ref.read(invoicesQueryProvider.notifier);
            final q = ref.watch(invoicesQueryProvider);
            return Column(
              children: [
                for (final i in page.items)
                  Opacity(
                    opacity: i.cancelled ? 0.55 : 1,
                    child: ListRow(
                      onTap: () => context.go('/invoices/${i.invoiceNo}'),
                      title: Text(
                        i.invoiceNo,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${i.memberName} · ${i.memberDisplayCode}\n${i.items.map((l) => '${l.programName} ${l.durationType.label}').join(', ')} · ${dateFmt.format(i.createdAt)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatPrice(i.total),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          PaidBadge(paid: i.paid, cancelled: i.cancelled),
                        ],
                      ),
                    ),
                  ),
                Pager(
                  page: page.page,
                  totalPages: page.totalPages,
                  totalElements: page.totalElements,
                  noun: 'invoices',
                  onPage: (p) => n.set(page: p, cancelled: () => q.cancelled),
                ),
              ],
            );
          },
        );
  }
}

class _PeriodBar extends ConsumerWidget {
  const _PeriodBar({required this.query, required this.onExport});
  final InvoicesQuery query;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(invoicesQueryProvider.notifier);
    final kind = query.period.kind;
    Future<void> pickCustom() async {
      final now = DateTime.now();
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(now.year + 1, 12, 31),
        initialDateRange: query.period.range() == null
            ? null
            : DateTimeRange(
                start: query.period.range()!.$1,
                end: query.period.range()!.$2,
              ),
      );
      if (r != null) {
        n.set(
          period: InvoicePeriod(PeriodKind.custom, r.start, r.end),
          cancelled: () => query.cancelled,
        );
      }
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final k in PeriodKind.values)
          ChoiceChip(
            label: Text(InvoicePeriod.label(k)),
            selected: kind == k,
            onSelected: (_) => k == PeriodKind.custom
                ? pickCustom()
                : n.set(
                    period: InvoicePeriod(k),
                    cancelled: () => query.cancelled,
                  ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            query.period.describe(),
            style: const TextStyle(
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: onExport,
          icon: const Icon(Icons.download, size: 18),
          label: const Text('Export CSV'),
        ),
      ],
    );
  }
}
