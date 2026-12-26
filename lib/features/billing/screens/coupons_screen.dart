import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/format.dart';
import '../../../core/layout/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../../programs/providers/programs_providers.dart';
import '../data/billing_repository.dart';
import '../models/billing.dart';
import '../providers/billing_providers.dart';

class CouponsScreen extends ConsumerWidget {
  const CouponsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return ListView(
      padding: EdgeInsets.all(narrow ? 16 : 28),
      children: [
        PageHeader(
          title: 'Coupons',
          subtitle:
              'Discounts for a program or a whole invoice · one use per member',
          actions: [
            FilledButton.icon(
              onPressed: () => showDialog(
                context: context,
                builder: (_) => const _CouponDialog(),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add coupon'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        ref
            .watch(couponsProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) =>
                  Center(child: Text(ApiException.from(e).message)),
              data: (list) => list.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(
                        child: Text(
                          'No coupons yet',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, c) {
                        final perRow = c.maxWidth >= 1100
                            ? 3
                            : (c.maxWidth >= 700 ? 2 : 1);
                        final w = (c.maxWidth - 16 * (perRow - 1)) / perRow;
                        return Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            for (final cp in list)
                              SizedBox(width: w, child: _CouponCard(cp)),
                          ],
                        );
                      },
                    ),
            ),
      ],
    );
  }
}

class _CouponCard extends ConsumerWidget {
  const _CouponCard(this.c);
  final Coupon c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateTime.now();
    final expired =
        c.validTo != null &&
        DateTime(today.year, today.month, today.day).isAfter(c.validTo!);
    final usedUp = c.usageLimit != null && c.usedCount >= c.usageLimit!;
    return Opacity(
      opacity: c.active && !expired ? 1 : 0.6,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      c.code,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: AppColors.plum,
                      ),
                    ),
                  ),
                  Switch(
                    value: c.active,
                    onChanged: (v) async {
                      try {
                        await ref
                            .read(billingRepositoryProvider)
                            .setCouponActive(c.code, v);
                        ref.invalidate(couponsProvider);
                      } catch (e) {
                        if (context.mounted) {
                          showSnack(
                            context,
                            ApiException.from(e).message,
                            error: true,
                          );
                        }
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'Edit',
                    onPressed: () => showDialog(
                      context: context,
                      builder: (_) => _CouponDialog(existing: c),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                  ),
                ],
              ),
              Text(
                c.discountLabel,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (c.description != null)
                Text(
                  c.description!,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  PastelBadge(
                    c.appliesTo,
                    c.invoiceScope ? Pastel.violet : Pastel.teal,
                  ),
                  if (c.minAmount != null)
                    PastelBadge(
                      'Min ${formatPrice(c.minAmount!)}',
                      Pastel.grey,
                    ),
                  PastelBadge(
                    'Used ${c.usedCount}${c.usageLimit == null ? '' : ' / ${c.usageLimit}'}',
                    usedUp ? Pastel.amber : Pastel.grey,
                  ),
                  if (expired) const PastelBadge('Expired', Pastel.amber),
                  if (!c.active) const PastelBadge('Inactive', Pastel.grey),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${dateFmt.format(c.validFrom)} → ${c.validTo == null ? 'no end date' : dateFmt.format(c.validTo!)}',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CouponDialog extends ConsumerStatefulWidget {
  const _CouponDialog({this.existing});
  final Coupon? existing;

  @override
  ConsumerState<_CouponDialog> createState() => _CouponDialogState();
}

class _CouponDialogState extends ConsumerState<_CouponDialog> {
  final _form = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.existing?.code ?? '');
  late final _desc = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late final _value = TextEditingController(
    text: _num(widget.existing?.discountValue),
  );
  late final _max = TextEditingController(
    text: _num(widget.existing?.maxDiscount),
  );
  late final _min = TextEditingController(
    text: _num(widget.existing?.minAmount),
  );
  late final _limit = TextEditingController(
    text: widget.existing?.usageLimit?.toString() ?? '',
  );
  late bool _invoiceScope = widget.existing?.invoiceScope ?? false;
  late bool _percent = widget.existing?.percent ?? true;
  late String? _programId = widget.existing?.programId;
  late DateTime _from = widget.existing?.validFrom ?? DateTime.now();
  late DateTime? _to = widget.existing?.validTo;
  bool _saving = false;

  static String _num(double? v) => v == null
      ? ''
      : (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2));

  @override
  void dispose() {
    for (final c in [_code, _desc, _value, _max, _min, _limit]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    double? d(TextEditingController c) =>
        c.text.trim().isEmpty ? null : double.parse(c.text.trim());
    try {
      await ref.read(billingRepositoryProvider).saveCoupon(
        widget.existing?.code,
        {
          'code': widget.existing?.code ?? _code.text.trim(),
          'description': _desc.text.trim(),
          'scope': _invoiceScope ? 'INVOICE' : 'PROGRAM',
          'programId': _invoiceScope ? null : _programId,
          'discountType': _percent ? 'PERCENT' : 'FLAT',
          'discountValue': d(_value),
          'maxDiscount': _percent ? d(_max) : null,
          'minAmount': d(_min),
          'validFrom': ymd(_from),
          'validTo': _to == null ? null : ymd(_to!),
          'usageLimit': _limit.text.trim().isEmpty
              ? null
              : int.parse(_limit.text.trim()),
        },
      );
      ref.invalidate(couponsProvider);
      if (!mounted) return;
      showSnack(context, 'Coupon saved');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      final err = ApiException.from(e);
      showSnack(
        context,
        err.fieldErrors.values.firstOrNull ?? err.message,
        error: true,
      );
    }
  }

  Future<void> _pick(bool from) async {
    final d = await showDatePicker(
      context: context,
      initialDate: from ? _from : (_to ?? _from),
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 5),
    );
    if (d != null) setState(() => from ? _from = d : _to = d);
  }

  @override
  Widget build(BuildContext context) {
    final money = [
      FilteringTextInputFormatter.allow(RegExp(r'^\d{0,8}(\.\d{0,2})?')),
    ];
    final programs = ref.watch(programsProvider).value ?? [];
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Add coupon'
            : 'Edit ${widget.existing!.code}',
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _code,
                  enabled: widget.existing == null,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_-]')),
                    LengthLimitingTextInputFormatter(20),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Code *',
                    hintText: 'e.g. NEWYEAR26',
                  ),
                  validator: (v) => (v ?? '').trim().length < 3
                      ? 'At least 3 characters'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _desc,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 14),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('One program')),
                    ButtonSegment(value: true, label: Text('Whole invoice')),
                  ],
                  selected: {_invoiceScope},
                  onSelectionChanged: (s) =>
                      setState(() => _invoiceScope = s.first),
                ),
                if (!_invoiceScope) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: _programId,
                    decoration: const InputDecoration(labelText: 'Program'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Any program'),
                      ),
                      for (final p in programs)
                        DropdownMenuItem(value: p.id, child: Text(p.name)),
                    ],
                    onChanged: (v) => setState(() => _programId = v),
                  ),
                ],
                const SizedBox(height: 14),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('Percent %')),
                    ButtonSegment(value: false, label: Text('Flat ₹')),
                  ],
                  selected: {_percent},
                  onSelectionChanged: (s) => setState(() => _percent = s.first),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _value,
                        inputFormatters: money,
                        decoration: InputDecoration(
                          labelText: 'Discount *',
                          suffixText: _percent ? '%' : null,
                          prefixText: _percent ? null : '₹ ',
                        ),
                        validator: (v) {
                          final x = double.tryParse((v ?? '').trim());
                          if (x == null || x <= 0) return 'Enter a value';
                          if (_percent && x > 100) return 'Max 100';
                          return null;
                        },
                      ),
                    ),
                    if (_percent) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _max,
                          inputFormatters: money,
                          decoration: const InputDecoration(
                            labelText: 'Max discount',
                            prefixText: '₹ ',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _min,
                        inputFormatters: money,
                        decoration: const InputDecoration(
                          labelText: 'Min amount',
                          prefixText: '₹ ',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _limit,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Total uses',
                          hintText: 'Unlimited',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _dateBox(
                        'Valid from *',
                        dateFmt.format(_from),
                        () => _pick(true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _dateBox(
                        'Valid to',
                        _to == null ? 'No end' : dateFmt.format(_to!),
                        () => _pick(false),
                        onClear: _to == null
                            ? null
                            : () => setState(() => _to = null),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }

  Widget _dateBox(
    String label,
    String value,
    VoidCallback onTap, {
    VoidCallback? onClear,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: onClear == null
            ? const Icon(Icons.calendar_today_outlined, size: 16)
            : IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: onClear,
              ),
      ),
      child: Text(value, overflow: TextOverflow.ellipsis),
    ),
  );
}
