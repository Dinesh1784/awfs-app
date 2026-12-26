import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../../core/format.dart';
import '../../../core/layout/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../data/billing_repository.dart';
import '../models/billing.dart';
import '../providers/billing_providers.dart';
import '../widgets/billing_widgets.dart';

class InvoiceDetailScreen extends ConsumerStatefulWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceNo});
  final String invoiceNo;

  @override
  ConsumerState<InvoiceDetailScreen> createState() =>
      _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends ConsumerState<InvoiceDetailScreen> {
  bool _busy = false;

  Future<void> _run(
    Invoice inv,
    Future<Invoice> Function() action,
    String msg,
  ) async {
    setState(() => _busy = true);
    try {
      await action();
      invalidateBilling(
        ref,
        invoiceNo: inv.invoiceNo,
        memberCode: inv.memberCode,
      );
      if (mounted) showSnack(context, msg);
    } catch (e) {
      if (mounted) {
        showSnack(context, ApiException.from(e).message, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markPaid(Invoice inv) async {
    final mode = await askPaymentMode(context);
    if (mode == null) return;
    await _run(
      inv,
      () => ref
          .read(billingRepositoryProvider)
          .setPayment(inv.invoiceNo, true, mode, inv.paymentNote),
      'Marked paid (${mode.label})',
    );
  }

  Future<void> _cancel(Invoice inv) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cancel ${inv.invoiceNo}?'),
        content: Text(
          '${inv.items.length == 1 ? 'Its membership' : 'Its ${inv.items.length} memberships'} will be cancelled '
          'and any coupons can be used again. ${inv.paid ? 'This invoice is PAID — refund separately if needed. ' : ''}'
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel invoice'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _run(
        inv,
        () => ref.read(billingRepositoryProvider).cancel(inv.invoiceNo),
        'Invoice cancelled',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return ref
        .watch(invoiceProvider(widget.invoiceNo))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(ApiException.from(e).message)),
          data: (inv) => ListView(
            padding: EdgeInsets.all(narrow ? 16 : 28),
            children: [
              PageHeader(
                leading: IconButton(
                  onPressed: () => context.go('/invoices'),
                  icon: const Icon(Icons.arrow_back),
                ),
                title: inv.invoiceNo,
                subtitle: 'Created ${dateFmt.format(inv.createdAt)}',
                actions: [
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(
                        '${AppConfig.apiBaseUrl}/invoices/${inv.invoiceNo}/pdf?download=true',
                      ),
                      webOnlyWindowName: '_self',
                    ),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Download PDF'),
                  ),
                  const SizedBox(width: 12),
                  if (!inv.cancelled) ...[
                    OutlinedButton(
                      onPressed: _busy ? null : () => _cancel(inv),
                      child: const Text('Cancel invoice'),
                    ),
                    const SizedBox(width: 12),
                    if (inv.paid)
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                inv,
                                () => ref
                                    .read(billingRepositoryProvider)
                                    .setPayment(
                                      inv.invoiceNo,
                                      false,
                                      null,
                                      inv.paymentNote,
                                    ),
                                'Marked unpaid',
                              ),
                        child: const Text('Mark unpaid'),
                      )
                    else
                      FilledButton.icon(
                        onPressed: _busy ? null : () => _markPaid(inv),
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Mark paid'),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: EdgeInsets.all(narrow ? 16 : 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          PaidBadge(paid: inv.paid, cancelled: inv.cancelled),
                          if (inv.paid && inv.paymentMode != null)
                            PastelBadge(
                              '${inv.paymentMode!.label} · ${dateFmt.format(inv.paidOn!)}',
                              Pastel.grey,
                            ),
                          IconButton(
                            tooltip: 'Copy invoice number',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.copy_rounded,
                              size: 16,
                              color: AppColors.plum,
                            ),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: inv.invoiceNo),
                              );
                              if (context.mounted) {
                                showSnack(context, 'Copied ${inv.invoiceNo}');
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      InkWell(
                        onTap: () => context.go('/users/${inv.memberCode}'),
                        child: Text(
                          '${inv.memberName} · ${inv.memberDisplayCode} · ${inv.memberMobile}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.plum,
                          ),
                        ),
                      ),
                      const Divider(height: 32),
                      for (final l in inv.items) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 6,
                              height: 40,
                              decoration: BoxDecoration(
                                color: l.pastel.fg,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${l.programName} · ${l.durationType.label}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${dateFmt.format(l.startDate)} → ${dateFmt.format(l.endDate)}'
                                    '${l.trainerName == null ? '' : ' · Trainer ${l.trainerName}'}',
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (l.discount > 0)
                                    Text(
                                      'Coupon ${l.couponCode}: − ${formatPrice(l.discount)}',
                                      style: const TextStyle(
                                        color: AppColors.success,
                                        fontSize: 13,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  formatPrice(l.lineTotal),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (l.discount > 0)
                                  Text(
                                    formatPrice(l.amount),
                                    style: const TextStyle(
                                      decoration: TextDecoration.lineThrough,
                                      color: AppColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                      ],
                      const Divider(height: 24),
                      _total('Subtotal', inv.subtotal),
                      if (inv.couponDiscount > 0)
                        _total('Coupon ${inv.couponCode}', -inv.couponDiscount),
                      if (inv.manualDiscount > 0)
                        _total(
                          'Staff discount (${inv.manualDiscountReason})',
                          -inv.manualDiscount,
                        ),
                      const SizedBox(height: 6),
                      _total('Total', inv.total, bold: true),
                      if (inv.paymentNote != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Note: ${inv.paymentNote}',
                          style: const TextStyle(color: AppColors.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
  }

  Widget _total(String label, double v, {bool bold = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: bold ? null : AppColors.textMuted,
              fontWeight: bold ? FontWeight.w700 : null,
            ),
          ),
        ),
        Text(
          v < 0 ? '− ${formatPrice(-v)}' : formatPrice(v),
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            fontSize: bold ? 20 : 14,
            color: v < 0 ? AppColors.success : null,
          ),
        ),
      ],
    ),
  );
}
