import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../models/billing.dart';

class PaidBadge extends StatelessWidget {
  const PaidBadge({super.key, required this.paid, this.cancelled = false});
  final bool paid;
  final bool cancelled;

  @override
  Widget build(BuildContext context) {
    if (cancelled) {
      return const PastelBadge('Cancelled', Pastel.grey, icon: Icons.block);
    }
    return paid
        ? const PastelBadge('Paid', Pastel.green, icon: Icons.check_circle)
        : const PastelBadge('Unpaid', Pastel.amber, icon: Icons.schedule);
  }
}

class MembershipStateBadge extends StatelessWidget {
  const MembershipStateBadge(this.m, {super.key});
  final Membership m;

  @override
  Widget build(BuildContext context) => switch (m.state) {
    'ACTIVE' => PastelBadge(
      'Active · ${m.daysLeft} day${m.daysLeft == 1 ? '' : 's'} left',
      m.daysLeft <= 7 ? Pastel.amber : Pastel.green,
      icon: Icons.circle,
    ),
    'UPCOMING' => const PastelBadge(
      'Upcoming',
      Pastel.violet,
      icon: Icons.upcoming,
    ),
    'EXPIRED' => const PastelBadge('Expired', Pastel.grey),
    _ => const PastelBadge('Cancelled', Pastel.grey, icon: Icons.block),
  };
}

/// Ask for a payment mode; returns null if cancelled.
Future<PaymentMode?> askPaymentMode(BuildContext context) =>
    showDialog<PaymentMode>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Mark as paid'),
        children: [
          for (final m in PaymentMode.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, m),
              child: Text(m.label),
            ),
        ],
      ),
    );
