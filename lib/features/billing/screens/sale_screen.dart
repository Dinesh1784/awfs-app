import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/debouncer.dart';
import '../../../core/format.dart';
import '../../../core/layout/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../../programs/models/program.dart';
import '../../programs/providers/programs_providers.dart';
import '../../users/data/users_repository.dart';
import '../../users/models/user.dart';
import '../../users/widgets/user_widgets.dart';
import '../data/billing_repository.dart';
import '../models/billing.dart';
import '../providers/billing_providers.dart';

class _Item {
  Program? program;
  DurationType? duration;
  DateTime? start; // null = automatic (after current membership, else today)
  String? trainerCode;
  final coupon = TextEditingController();
}

/// Sell one or more programs to a member → memberships + one invoice.
class SaleScreen extends ConsumerStatefulWidget {
  const SaleScreen({super.key, this.memberCode, this.planId});
  final String? memberCode;

  /// Preselect this plan (used by Renew on the Dashboard).
  final String? planId;

  @override
  ConsumerState<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends ConsumerState<SaleScreen> {
  User? _member;
  final _items = <_Item>[];
  final _invoiceCoupon = TextEditingController();
  final _manual = TextEditingController();
  final _reason = TextEditingController();
  final _note = TextEditingController();
  bool _paid = true;
  PaymentMode _mode = PaymentMode.cash;

  Quote? _quote;
  String? _quoteError;
  bool _quoting = false;
  bool _saving = false;
  Timer? _debounce;
  int _quoteSeq = 0;
  String? _lastQuoteBody;

  @override
  void initState() {
    super.initState();
    if (widget.memberCode != null) {
      ref
          .read(usersRepositoryProvider)
          .get(widget.memberCode!)
          .then((u) {
            if (mounted && u.role == Role.member) _setMember(u);
          })
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [
      _invoiceCoupon,
      _manual,
      _reason,
      _note,
      ..._items.map((i) => i.coupon),
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setMember(User u) {
    setState(() => _member = u);
    _refreshQuote();
  }

  /// Adds a line with the default program's monthly plan preselected.
  void _addItem(List<Program> programs) {
    final used = _items.map((i) => i.program?.id).toSet();
    final sellable = programs
        .where(
          (p) =>
              p.active && p.plans.any((x) => x.active) && !used.contains(p.id),
        )
        .toList();
    if (sellable.isEmpty) return;
    // First line: the plan asked for (Renew), else the default program's first price.
    final wanted = _items.isEmpty && widget.planId != null
        ? sellable
              .where(
                (p) => p.plans.any((x) => x.active && x.id == widget.planId),
              )
              .firstOrNull
        : null;
    final p =
        wanted ??
        sellable.firstWhere((p) => p.isDefault, orElse: () => sellable.first);
    final it = _Item()
      ..program = p
      ..duration = wanted != null
          ? p.plans.firstWhere((x) => x.id == widget.planId).durationType
          : DurationType.values.firstWhere((d) => p.activePlan(d) != null);
    setState(() => _items.add(it));
    _refreshQuote();
  }

  Map<String, dynamic>? _body() {
    if (_member == null || _items.isEmpty) return null;
    if (_items.any(
      (i) =>
          i.program == null ||
          i.duration == null ||
          i.program!.activePlan(i.duration!) == null,
    )) {
      return null;
    }
    String? t(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    String? code(TextEditingController c) => t(c)?.toUpperCase();
    return {
      'memberCode': _member!.personCode,
      'items': [
        for (final i in _items)
          {
            'planId': i.program!.activePlan(i.duration!)!.id,
            'startDate': i.start == null ? null : ymd(i.start!),
            'trainerCode': i.trainerCode,
            'couponCode': code(i.coupon),
          },
      ],
      'invoiceCouponCode': code(_invoiceCoupon),
      'manualDiscount': double.tryParse(_manual.text.trim()) ?? 0,
      'manualDiscountReason': t(_reason),
      'paid': _paid,
      'paymentMode': _paid ? _mode.api : null,
      'paymentNote': t(_note),
    };
  }

  void _refreshQuote({bool now = false}) {
    _debounce?.cancel();
    _debounce = Timer(Duration(milliseconds: now ? 0 : 400), () async {
      final body = _body();
      if (body == null) {
        _lastQuoteBody = null;
        setState(() {
          _quote = null;
          _quoteError = null;
        });
        return;
      }
      // Same request as last time (e.g. only a space or letter case changed): no API call.
      final key = body.toString();
      if (!now && key == _lastQuoteBody) return;
      _lastQuoteBody = key;
      final seq = ++_quoteSeq;
      setState(() => _quoting = true);
      try {
        final q = await ref.read(billingRepositoryProvider).preview(body);
        if (!mounted || seq != _quoteSeq) return;
        setState(() {
          _quote = q;
          _quoteError = null;
        });
      } catch (e) {
        if (!mounted || seq != _quoteSeq) return;
        setState(() {
          _quote = null;
          _quoteError = ApiException.from(e).message;
        });
      } finally {
        if (mounted && seq == _quoteSeq) setState(() => _quoting = false);
      }
    });
  }

  Future<void> _save() async {
    final body = _body();
    if (body == null || _quote == null) return;
    setState(() => _saving = true); // Save disabled until the response arrives.
    try {
      final inv = await ref.read(billingRepositoryProvider).sell(body);
      if (!mounted) return;
      invalidateBilling(ref, memberCode: _member!.personCode);
      showSnack(context, 'Invoice ${inv.invoiceNo} created');
      context.go('/invoices/${inv.invoiceNo}');
    } catch (e) {
      if (!mounted) return;
      showSnack(context, ApiException.from(e).message, error: true);
      _refreshQuote(now: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final wide = MediaQuery.sizeOf(context).width >= 1200;
    final programs = ref.watch(programsProvider);
    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Member',
          icon: Icons.person_outline,
          child: _memberSection(),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Programs',
          icon: Icons.card_membership_outlined,
          child: programs.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text(ApiException.from(e).message),
            data: (list) {
              if (_items.isEmpty && list.isNotEmpty) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && _items.isEmpty) _addItem(list);
                });
              }
              return _programsSection(list);
            },
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Discounts',
          icon: Icons.local_offer_outlined,
          child: _discountSection(),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Payment',
          icon: Icons.payments_outlined,
          child: _paymentSection(),
        ),
      ],
    );
    final summary = _Summary(
      quote: _quote,
      error: _quoteError,
      loading: _quoting,
      saving: _saving,
      canSave: _quote != null && !_quoting && !_saving,
      paid: _paid,
      onSave: _save,
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            context.go('/invoices'),
      },
      child: ListView(
        padding: EdgeInsets.all(narrow ? 16 : 28),
        children: [
          PageHeader(
            leading: IconButton(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: 'New membership',
            subtitle: 'Creates the membership(s) and one invoice',
          ),
          const SizedBox(height: 24),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: form),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: summary),
              ],
            )
          else ...[
            form,
            const SizedBox(height: 16),
            summary,
          ],
        ],
      ),
    );
  }

  Widget _memberSection() {
    if (_member != null) {
      final u = _member!;
      return Row(
        children: [
          UserAvatar(u, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  u.fullName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${u.displayCode} · ${u.mobile}',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _saving
                ? null
                : () => setState(() {
                    _member = null;
                    _quote = null;
                    _quoteError = null;
                  }),
            child: const Text('Change'),
          ),
        ],
      );
    }
    return _MemberPicker(onSelected: _setMember);
  }

  Widget _programsSection(List<Program> programs) {
    final used = _items.map((i) => i.program?.id).toSet();
    final canAdd = programs.any(
      (p) => p.active && p.plans.any((x) => x.active) && !used.contains(p.id),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var n = 0; n < _items.length; n++) ...[
          _itemEditor(n, programs),
          const SizedBox(height: 12),
        ],
        if (canAdd)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _saving ? null : () => _addItem(programs),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add another program'),
            ),
          ),
      ],
    );
  }

  Widget _itemEditor(int n, List<Program> programs) {
    final it = _items[n];
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final others = _items
        .where((x) => x != it)
        .map((x) => x.program?.id)
        .toSet();
    final sellable = programs
        .where(
          (p) =>
              p.active &&
              p.plans.any((x) => x.active) &&
              !others.contains(p.id),
        )
        .toList();
    final q = _quote != null && n < _quote!.lines.length
        ? _quote!.lines[n]
        : null;
    final trainers = ref.watch(activeTrainersProvider);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        color: AppColors.background,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: it.program?.id,
                  decoration: const InputDecoration(labelText: 'Program'),
                  items: [
                    for (final p in sellable)
                      DropdownMenuItem(value: p.id, child: Text(p.name)),
                  ],
                  onChanged: (id) {
                    final p = programs.firstWhere((x) => x.id == id);
                    setState(() {
                      it.program = p;
                      it.duration = DurationType.values.firstWhere(
                        (d) => p.activePlan(d) != null,
                      );
                      it.trainerCode = null;
                    });
                    _refreshQuote();
                  },
                ),
              ),
              if (_items.length > 1)
                IconButton(
                  tooltip: 'Remove',
                  onPressed: () {
                    setState(() => _items.removeAt(n).coupon.dispose());
                    _refreshQuote();
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (it.program != null)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final d in DurationType.values)
                  if (it.program!.activePlan(d) != null)
                    ChoiceChip(
                      label: Text(
                        '${d.label} · ${formatPrice(it.program!.activePlan(d)!.price)}',
                      ),
                      selected: it.duration == d,
                      onSelected: (_) {
                        setState(() => it.duration = d);
                        _refreshQuote();
                      },
                    ),
              ],
            ),
          const SizedBox(height: 12),
          Flex(
            direction: narrow ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _flex(
                narrow,
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(
                      context: context,
                      initialDate: it.start ?? q?.startDate ?? now,
                      firstDate: DateTime(now.year - 1),
                      lastDate: DateTime(now.year + 2),
                    );
                    if (d != null) {
                      setState(() => it.start = d);
                      _refreshQuote();
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: it.start == null
                          ? 'Start date (automatic)'
                          : 'Start date',
                      suffixIcon: it.start == null
                          ? const Icon(Icons.calendar_today_outlined, size: 18)
                          : IconButton(
                              tooltip: 'Use automatic date',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                setState(() => it.start = null);
                                _refreshQuote();
                              },
                            ),
                    ),
                    child: Text(
                      q == null
                          ? (it.start == null
                                ? 'Automatic'
                                : dateFmt.format(it.start!))
                          : '${dateFmt.format(q.startDate)} → ${dateFmt.format(q.endDate)}',
                    ),
                  ),
                ),
              ),
              SizedBox(width: narrow ? 0 : 12, height: narrow ? 12 : 0),
              _flex(
                narrow,
                TextField(
                  controller: it.coupon,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Program coupon',
                    prefixIcon: const Icon(
                      Icons.local_offer_outlined,
                      size: 18,
                    ),
                    helperText: q != null && q.discount > 0
                        ? '− ${formatPrice(q.discount)}'
                        : null,
                  ),
                  onChanged: (_) => _refreshQuote(),
                ),
              ),
            ],
          ),
          if (it.program?.requiresTrainer ?? false) ...[
            const SizedBox(height: 12),
            trainers.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(ApiException.from(e).message),
              data: (list) => DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: it.trainerCode,
                decoration: const InputDecoration(labelText: 'Trainer *'),
                items: [
                  for (final t in list)
                    DropdownMenuItem(
                      value: t.personCode,
                      child: Text('${t.fullName} · ${t.displayCode}'),
                    ),
                ],
                onChanged: (v) {
                  setState(() => it.trainerCode = v);
                  _refreshQuote();
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _flex(bool narrow, Widget child) =>
      narrow ? child : Expanded(child: child);

  Widget _discountSection() {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final manual = double.tryParse(_manual.text.trim()) ?? 0;
    return Column(
      children: [
        TextField(
          controller: _invoiceCoupon,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Invoice coupon',
            prefixIcon: Icon(Icons.receipt_long_outlined, size: 18),
            helperText: 'Applied on the subtotal, after program coupons',
          ),
          onChanged: (_) => _refreshQuote(),
        ),
        const SizedBox(height: 14),
        Flex(
          direction: narrow ? Axis.vertical : Axis.horizontal,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _flex(
              narrow,
              TextField(
                controller: _manual,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(r'^\d{0,8}(\.\d{0,2})?'),
                  ),
                ],
                decoration: const InputDecoration(
                  labelText: 'Staff discount',
                  prefixText: '₹ ',
                ),
                onChanged: (_) {
                  setState(() {});
                  _refreshQuote();
                },
              ),
            ),
            SizedBox(width: narrow ? 0 : 12, height: narrow ? 14 : 0),
            _flex(
              narrow,
              TextField(
                controller: _reason,
                decoration: InputDecoration(
                  labelText: manual > 0 ? 'Reason *' : 'Reason',
                ),
                onChanged: (_) => _refreshQuote(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _paymentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _paid,
          onChanged: (v) => setState(() => _paid = v),
          title: Text(_paid ? 'Paid now' : 'Payment pending'),
          subtitle: Text(
            _paid
                ? 'Invoice is marked paid today'
                : 'Can be marked paid later from the invoice',
          ),
        ),
        if (_paid) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in PaymentMode.values)
                ChoiceChip(
                  label: Text(m.label),
                  selected: _mode == m,
                  onSelected: (_) => setState(() => _mode = m),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _note,
          decoration: const InputDecoration(
            labelText: 'Payment note (e.g. UPI ref)',
          ),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.quote,
    required this.error,
    required this.loading,
    required this.saving,
    required this.canSave,
    required this.paid,
    required this.onSave,
  });
  final Quote? quote;
  final String? error;
  final bool loading;
  final bool saving;
  final bool canSave;
  final bool paid;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final q = quote;
    Widget row(String l, double v, {bool minus = false, bool bold = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l,
                  style: TextStyle(
                    color: bold ? null : AppColors.textMuted,
                    fontWeight: bold ? FontWeight.w700 : null,
                  ),
                ),
              ),
              Text(
                '${minus ? '− ' : ''}${formatPrice(v)}',
                style: TextStyle(
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  fontSize: bold ? 20 : 14,
                  color: minus ? AppColors.success : null,
                ),
              ),
            ],
          ),
        );
    return SectionCard(
      title: 'Summary',
      icon: Icons.receipt_outlined,
      trailing: loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                error!,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          if (q == null && error == null)
            const Text(
              'Choose a member and a program to see the price.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          if (q != null) ...[
            for (final l in q.lines) ...[
              row('${l.programName} · ${l.durationType.label}', l.amount),
              if (l.discount > 0)
                row('  Coupon ${l.couponCode}', l.discount, minus: true),
            ],
            const Divider(height: 20),
            row('Subtotal', q.subtotal),
            if (q.couponDiscount > 0)
              row(
                'Coupon ${q.invoiceCouponCode}',
                q.couponDiscount,
                minus: true,
              ),
            if (q.manualDiscount > 0)
              row('Staff discount', q.manualDiscount, minus: true),
            const Divider(height: 20),
            row('Total', q.total, bold: true),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: canSave ? onSave : null,
            icon: saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check, size: 18),
            label: Text(
              saving
                  ? 'Saving…'
                  : (paid
                        ? 'Create invoice (paid)'
                        : 'Create invoice (unpaid)'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Search active members by code, name or mobile.
class _MemberPicker extends ConsumerStatefulWidget {
  const _MemberPicker({required this.onSelected});
  final ValueChanged<User> onSelected;

  @override
  ConsumerState<_MemberPicker> createState() => _MemberPickerState();
}

class _MemberPickerState extends ConsumerState<_MemberPicker> {
  final _ctl = TextEditingController();
  final _focus = FocusNode();
  late final _search = DebouncedSearch<User>(
    (q) async =>
        (await ref
                .read(usersRepositoryProvider)
                .list(query: q, role: Role.member, size: 8))
            .items
            .where((u) => u.isActive)
            .toList(),
  );

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<User>(
      textEditingController: _ctl,
      focusNode: _focus,
      displayStringForOption: (u) => u.displayCode,
      optionsBuilder: (v) => _search(v.text),
      onSelected: widget.onSelected,
      fieldViewBuilder: (context, ctl, focus, _) => TextField(
        controller: ctl,
        focusNode: focus,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Find member',
          hintText: 'Code, name, mobile or last 4 digits',
          prefixIcon: Icon(Icons.search, size: 18),
        ),
      ),
      optionsViewBuilder: (context, onSelect, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420, maxHeight: 300),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final u in options)
                  ListTile(
                    leading: UserAvatar(u),
                    title: Text(u.fullName),
                    subtitle: Text('${u.displayCode} · ${u.mobile}'),
                    onTap: () => onSelect(u),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
