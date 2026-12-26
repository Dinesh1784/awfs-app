import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../users/data/users_repository.dart';
import '../../users/models/user.dart';
import '../data/billing_repository.dart';
import '../models/billing.dart';

class InvoicesQuery {
  const InvoicesQuery({
    this.text = '',
    this.paid,
    this.cancelled = false,
    this.page = 0,
    this.period = const InvoicePeriod(PeriodKind.thisMonth),
  });
  final String text;
  final InvoicePeriod period;
  final bool? paid;

  /// false = active only, true = cancelled only, null = all
  final bool? cancelled;
  final int page;
}

class InvoicesQueryNotifier extends Notifier<InvoicesQuery> {
  @override
  InvoicesQuery build() => const InvoicesQuery();

  void set({
    String? text,
    bool? Function()? paid,
    bool? Function()? cancelled,
    InvoicePeriod? period,
    int page = 0,
  }) => state = InvoicesQuery(
    text: text ?? state.text,
    period: period ?? state.period,
    paid: paid != null ? paid() : state.paid,
    cancelled: cancelled != null ? cancelled() : state.cancelled,
    page: page,
  );
}

final invoicesQueryProvider =
    NotifierProvider<InvoicesQueryNotifier, InvoicesQuery>(
      InvoicesQueryNotifier.new,
    );

final invoicesPageProvider = FutureProvider.autoDispose<PageResult<Invoice>>((
  ref,
) {
  final q = ref.watch(invoicesQueryProvider);
  return ref
      .watch(billingRepositoryProvider)
      .invoices(
        q: q.text,
        paid: q.paid,
        cancelled: q.cancelled,
        period: q.period,
        page: q.page,
      );
});

final invoiceStatsProvider = FutureProvider.autoDispose<InvoiceStats>(
  (ref) => ref
      .watch(billingRepositoryProvider)
      .invoiceStats(ref.watch(invoicesQueryProvider.select((q) => q.period))),
);

final invoiceProvider = FutureProvider.autoDispose.family<Invoice, String>(
  (ref, no) => ref.watch(billingRepositoryProvider).invoice(no),
);

final membershipSummaryProvider = FutureProvider.autoDispose
    .family<MembershipSummary, String>(
      (ref, code) =>
          ref.watch(billingRepositoryProvider).membershipSummary(code),
    );

/// (member code, page) → one page of the member's full history.
final membershipHistoryProvider = FutureProvider.autoDispose
    .family<PageResult<Membership>, (String, int)>(
      (ref, k) =>
          ref.watch(billingRepositoryProvider).memberships(k.$1, page: k.$2),
    );

final couponsProvider = FutureProvider.autoDispose<List<Coupon>>(
  (ref) => ref.watch(billingRepositoryProvider).coupons(),
);

/// Active trainers, for programs that need one.
final activeTrainersProvider = FutureProvider.autoDispose<List<User>>(
  (ref) async =>
      (await ref
              .watch(usersRepositoryProvider)
              .list(role: Role.trainer, status: UserStatus.active, size: 100))
          .items,
);

void invalidateBilling(dynamic ref, {String? invoiceNo, String? memberCode}) {
  ref.invalidate(invoicesPageProvider);
  ref.invalidate(invoiceStatsProvider);
  ref.invalidate(couponsProvider);
  if (invoiceNo != null) ref.invalidate(invoiceProvider(invoiceNo));
  if (memberCode != null) {
    ref.invalidate(membershipSummaryProvider(memberCode));
    ref.invalidate(membershipHistoryProvider);
  }
}
