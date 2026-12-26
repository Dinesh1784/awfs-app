import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../models/billing.dart';
import '../providers/billing_providers.dart';
import 'billing_widgets.dart';

/// Member page card: current/upcoming + 3 recent past. Fixed size; full history is a paged page.
class MembershipsCard extends ConsumerWidget {
  const MembershipsCard({
    super.key,
    required this.memberCode,
    required this.canSell,
  });
  final String memberCode;
  final bool canSell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      title: 'Memberships',
      icon: Icons.card_membership_outlined,
      trailing: canSell
          ? TextButton.icon(
              onPressed: () => context.go('/sales/new?member=$memberCode'),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('New'),
            )
          : null,
      child: ref
          .watch(membershipSummaryProvider(memberCode))
          .when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text(ApiException.from(e).message),
            data: (s) {
              if (s.total == 0) {
                return const Text(
                  'No memberships yet.',
                  style: TextStyle(color: AppColors.textMuted),
                );
              }
              final shown = s.current.length + s.recentPast.length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (s.current.isNotEmpty) ...[
                    const _Label('Current & upcoming'),
                    for (final m in s.current) MembershipRow(m),
                  ],
                  if (s.recentPast.isNotEmpty) ...[
                    if (s.current.isNotEmpty) const Divider(height: 20),
                    const _Label('Recent'),
                    for (final m in s.recentPast) MembershipRow(m),
                  ],
                  if (s.total > shown)
                    ViewAllFooter(
                      label: 'Full history (${s.total})',
                      onTap: () => context.go('/users/$memberCode/memberships'),
                    ),
                ],
              );
            },
          ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        letterSpacing: 1,
        fontWeight: FontWeight.w700,
        color: AppColors.textMuted,
      ),
    ),
  );
}

/// One membership; tap opens its invoice.
class MembershipRow extends StatelessWidget {
  const MembershipRow(this.m, {super.key});
  final Membership m;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => context.go('/invoices/${m.invoiceNo}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 44,
              decoration: BoxDecoration(
                color: m.pastel.fg,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${m.programName} · ${m.durationType.label} · ${formatPrice(m.price)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${dateFmt.format(m.startDate)} → ${dateFmt.format(m.endDate)}',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      MembershipStateBadge(m),
                      if (m.state != 'CANCELLED') PaidBadge(paid: m.paid),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
