import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/format.dart';
import '../../../core/layout/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../data/programs_repository.dart';
import '../models/program.dart';
import '../providers/programs_providers.dart';

/// Runs an API action, refreshes the list and shows a message. Returns true on success.
Future<bool> _run(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action,
  String success,
) async {
  try {
    await action();
    ref.invalidate(programsProvider);
    if (context.mounted) showSnack(context, success);
    return true;
  } catch (e) {
    if (context.mounted) {
      showSnack(context, ApiException.from(e).message, error: true);
    }
    return false;
  }
}

class ProgramsScreen extends ConsumerWidget {
  const ProgramsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final programs = ref.watch(programsProvider);
    return ListView(
      padding: EdgeInsets.all(narrow ? 16 : 28),
      children: [
        PageHeader(
          title: 'Programs & plans',
          subtitle: 'Prices per program and duration',
          actions: [
            FilledButton.icon(
              onPressed: () => showDialog(
                context: context,
                builder: (_) => const _ProgramDialog(),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add program'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        programs.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Center(
            child: Column(
              children: [
                Text(ApiException.from(e).message),
                TextButton(
                  onPressed: () => ref.invalidate(programsProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          data: (list) => list.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(
                    child: Text(
                      'No programs yet',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final p in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _ProgramCard(p),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _ProgramCard extends ConsumerStatefulWidget {
  const _ProgramCard(this.program);
  final Program program;

  @override
  ConsumerState<_ProgramCard> createState() => _ProgramCardState();
}

class _ProgramCardState extends ConsumerState<_ProgramCard> {
  bool _busy = false;

  Program get p => widget.program;

  Future<void> _act(Future<void> Function() action, String msg) async {
    setState(() => _busy = true);
    await _run(context, ref, action, msg);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _toggleActive() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p.active ? 'Deactivate ${p.name}?' : 'Activate ${p.name}?'),
        content: Text(
          p.active
              ? 'Its plans can no longer be sold. Existing memberships are not affected.'
              : '${p.name} and its active plans can be sold again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: p.active
                ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(p.active ? 'Deactivate' : 'Activate'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _act(
        () => ref.read(programsRepositoryProvider).setActive(p.id, !p.active),
        p.active ? '${p.name} deactivated' : '${p.name} activated',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return Opacity(
      opacity: p.active ? 1 : 0.6,
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(narrow ? 16 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.pastel.bg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      p.name.characters.first.toUpperCase(),
                      style: TextStyle(
                        color: p.pastel.fg,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: Theme.of(context).textTheme.titleLarge,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (p.description != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            p.description!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (p.isDefault)
                              const PastelBadge(
                                'Default',
                                Pastel.violet,
                                icon: Icons.star_rounded,
                              ),
                            if (p.requiresTrainer)
                              const PastelBadge(
                                'Needs trainer',
                                Pastel.amber,
                                icon: Icons.person,
                              ),
                            PastelBadge(
                              p.active ? 'Active' : 'Inactive',
                              p.active ? Pastel.green : Pastel.grey,
                              icon: Icons.circle,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_busy)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  PopupMenuButton<String>(
                    tooltip: 'Program actions',
                    enabled: !_busy,
                    onSelected: (v) => switch (v) {
                      'edit' => showDialog(
                        context: context,
                        builder: (_) => _ProgramDialog(existing: p),
                      ),
                      'default' => _act(
                        () => ref
                            .read(programsRepositoryProvider)
                            .makeDefault(p.id),
                        '${p.name} is now the default',
                      ),
                      _ => _toggleActive(),
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      if (!p.isDefault && p.active)
                        const PopupMenuItem(
                          value: 'default',
                          child: Text('Set as default'),
                        ),
                      if (!p.isDefault)
                        PopupMenuItem(
                          value: 'status',
                          child: Text(p.active ? 'Deactivate' : 'Activate'),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, c) {
                  final perRow = c.maxWidth >= 760 ? 4 : 2;
                  final w = (c.maxWidth - 12 * (perRow - 1)) / perRow;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final d in DurationType.values)
                        SizedBox(
                          width: w,
                          child: _PriceTile(
                            program: p,
                            duration: d,
                            enabled: p.active && !_busy,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One duration's price. Tap to edit, or "+ Add price" when none exists.
class _PriceTile extends ConsumerWidget {
  const _PriceTile({
    required this.program,
    required this.duration,
    required this.enabled,
  });
  final Program program;
  final DurationType duration;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = program.activePlan(duration);
    final monthly = plan == null ? null : plan.price / duration.months;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: enabled
          ? () => showDialog(
              context: context,
              builder: (_) => _PriceDialog(
                program: program,
                duration: duration,
                plan: plan,
              ),
            )
          : null,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: plan == null ? AppColors.surface : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    duration.label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (plan != null && enabled)
                  const Icon(
                    Icons.edit_outlined,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (plan == null)
              Text(
                enabled ? '+ Add price' : 'No price',
                style: TextStyle(
                  color: enabled ? AppColors.plum : AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              )
            else ...[
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatPrice(plan.price),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                duration.months == 1
                    ? 'per month'
                    : '${formatPrice(monthly!)} / month',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PriceDialog extends ConsumerStatefulWidget {
  const _PriceDialog({
    required this.program,
    required this.duration,
    this.plan,
  });
  final Program program;
  final DurationType duration;
  final Plan? plan;

  @override
  ConsumerState<_PriceDialog> createState() => _PriceDialogState();
}

class _PriceDialogState extends ConsumerState<_PriceDialog> {
  late final _price = TextEditingController(
    text: widget.plan == null
        ? ''
        : (widget.plan!.price == widget.plan!.price.roundToDouble()
              ? widget.plan!.price.toInt().toString()
              : widget.plan!.price.toStringAsFixed(2)),
  );
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(programsRepositoryProvider);
    final price = double.parse(_price.text.trim());
    final ok = await _run(
      context,
      ref,
      () => widget.plan == null
          ? repo.addPlan(widget.program.id, widget.duration, price)
          : repo.updatePrice(widget.plan!.id, price, widget.plan!.description),
      '${widget.program.name} ${widget.duration.label}: ${formatPrice(price)}',
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    setState(() => _saving = true);
    final ok = await _run(
      context,
      ref,
      () => ref
          .read(programsRepositoryProvider)
          .setPlanActive(widget.plan!.id, false),
      '${widget.duration.label} price removed',
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.program.name} · ${widget.duration.label}'),
      content: SizedBox(
        width: 360,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _price,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(r'^\d{0,8}(\.\d{0,2})?'),
                  ),
                ],
                decoration: InputDecoration(
                  labelText:
                      'Price for ${widget.duration.months} month${widget.duration.months > 1 ? 's' : ''} *',
                  prefixText: '₹ ',
                ),
                validator: (v) {
                  final d = double.tryParse((v ?? '').trim());
                  if (d == null) return 'Enter a price';
                  if (d < 0) return 'Cannot be negative';
                  return null;
                },
                onFieldSubmitted: (_) => _saving ? null : _save(),
              ),
              const SizedBox(height: 10),
              const Text(
                'Changing the price affects new memberships only.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.plan != null)
          TextButton(
            onPressed: _saving ? null : _remove,
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Remove'),
          ),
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
}

class _ProgramDialog extends ConsumerStatefulWidget {
  const _ProgramDialog({this.existing});
  final Program? existing;

  @override
  ConsumerState<_ProgramDialog> createState() => _ProgramDialogState();
}

class _ProgramDialogState extends ConsumerState<_ProgramDialog> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _desc = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late bool _trainer = widget.existing?.requiresTrainer ?? false;
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  String? _nameError;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _nameError = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(programsRepositoryProvider);
    final name = _name.text.trim();
    final desc = _desc.text.trim().isEmpty ? null : _desc.text.trim();
    try {
      if (widget.existing == null) {
        await repo.create(name, desc, _trainer);
      } else {
        await repo.update(widget.existing!.id, name, desc, _trainer);
      }
      ref.invalidate(programsProvider);
      if (!mounted) return;
      showSnack(
        context,
        widget.existing == null ? 'Program $name added' : 'Program saved',
      );
      Navigator.pop(context);
    } catch (e) {
      final err = ApiException.from(e);
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (err.isConflict) {
          _nameError = 'A program with this name already exists';
        }
      });
      if (!err.isConflict) showSnack(context, err.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Add program'
            : 'Edit ${widget.existing!.name}',
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
                decoration: InputDecoration(
                  labelText: 'Name *',
                  hintText: 'e.g. Yoga, CrossFit',
                  errorText: _nameError,
                ),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _desc,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _trainer,
                onChanged: (v) => setState(() => _trainer = v),
                title: const Text('Needs a trainer'),
                subtitle: const Text(
                  'A trainer must be assigned when selling this program',
                ),
              ),
              if (widget.existing == null)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Add prices after creating the program.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ),
            ],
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
}
