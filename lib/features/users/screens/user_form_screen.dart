import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/debouncer.dart';
import '../../../core/layout/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../data/users_repository.dart';
import '../models/user.dart';
import '../providers/users_providers.dart';

final _dateFmt = DateFormat('dd MMM yyyy');

/// Register (code == null) or edit an existing user.
class UserFormScreen extends ConsumerWidget {
  const UserFormScreen({super.key, this.code});
  final String? code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (code == null) return const _UserForm();
    return ref
        .watch(userProvider(code!))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(ApiException.from(e).message)),
          data: (u) => _UserForm(existing: u),
        );
  }
}

class _UserForm extends ConsumerStatefulWidget {
  const _UserForm({this.existing});
  final User? existing;

  @override
  ConsumerState<_UserForm> createState() => _UserFormState();
}

class _UserFormState extends ConsumerState<_UserForm> {
  final _formKey = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  Map<String, String> _serverErrors = {};
  bool _saving = false;
  bool _submitted = false;

  late Role _role;
  late NamePrefix _prefix;
  late Gender _gender;
  String? _bloodGroup;
  DateTime? _dob;
  late DateTime _joining;

  bool get _isEdit => widget.existing != null;

  TextEditingController c(String key) =>
      _c.putIfAbsent(key, TextEditingController.new);

  @override
  void initState() {
    super.initState();
    final u = widget.existing;
    if (u == null) {
      _role = Role.member;
      _applyRoleDefaults();
      _joining = DateTime.now();
      return;
    }
    _role = u.role;
    _prefix = u.namePrefix;
    _gender = u.gender;
    _bloodGroup = u.bloodGroup;
    _dob = u.dateOfBirth;
    _joining = u.joiningDate;
    final values = {
      'name': u.name,
      'mobile': u.mobile,
      'email': u.email,
      'doorNo': u.doorNo,
      'addressLine1': u.addressLine1,
      'addressLine2': u.addressLine2,
      'landmark': u.landmark,
      'city': u.city,
      'state': u.state,
      'pincode': u.pincode,
      'emergencyContactName': u.emergencyContactName,
      'emergencyContactMobile': u.emergencyContactMobile,
      'occupation': u.occupation,
      'organization': u.organization,
      'sourceOfDiscovery': u.sourceOfDiscovery,
      'referredByPersonCode': u.referredByPersonCode,
      'referredByName': u.referredByName,
      'specialization': u.specialization,
    };
    values.forEach((k, v) => c(k).text = v ?? '');
  }

  /// Members are women: default Female + Ms (staff can still change both).
  void _applyRoleDefaults() {
    _gender = Gender.female;
    _prefix = NamePrefix.ms;
  }

  @override
  void dispose() {
    for (final ctl in _c.values) {
      ctl.dispose();
    }
    super.dispose();
  }

  String? _t(String key) {
    final v = c(key).text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _save() async {
    setState(() {
      _serverErrors = {};
      _submitted = true;
    });
    final valid = _formKey.currentState!.validate();
    if (!valid || _dob == null || _bloodGroup == null) {
      showSnack(context, 'Please fix the highlighted fields', error: true);
      return;
    }
    final isMember = _role == Role.member;
    final details = UserDetails(
      namePrefix: _prefix,
      name: _t('name')!,
      gender: _gender,
      bloodGroup: _bloodGroup!,
      dateOfBirth: _dob!,
      mobile: _t('mobile')!,
      email: _t('email'),
      doorNo: _t('doorNo'),
      addressLine1: _t('addressLine1')!,
      addressLine2: _t('addressLine2'),
      landmark: _t('landmark'),
      city: _t('city')!,
      state: _t('state')!,
      pincode: _t('pincode')!,
      emergencyContactName: _t('emergencyContactName')!,
      emergencyContactMobile: _t('emergencyContactMobile')!,
      joiningDate: _joining,
      occupation: isMember ? _t('occupation') : null,
      organization: isMember ? _t('organization') : null,
      sourceOfDiscovery: isMember ? _t('sourceOfDiscovery') : null,
      referredByPersonCode: isMember ? _t('referredByPersonCode') : null,
      referredByName: isMember ? _t('referredByName') : null,
      specialization: _role == Role.trainer ? _t('specialization') : null,
    );

    setState(() => _saving = true); // Save disabled until the response arrives.
    try {
      final repo = ref.read(usersRepositoryProvider);
      final saved = _isEdit
          ? await repo.update(widget.existing!.personCode, details)
          : await repo.create(_role, details);
      if (!mounted) return;
      invalidateUsers(ref, saved.personCode);
      showSnack(
        context,
        _isEdit
            ? 'Saved ${saved.displayCode}'
            : 'Registered ${saved.displayCode}',
      );
      context.go('/users/${saved.personCode}');
    } catch (e) {
      final err = ApiException.from(e);
      if (!mounted) return;
      setState(() {
        _serverErrors = {...err.fieldErrors};
        if (err.isConflict && err.message.toLowerCase().contains('mobile')) {
          _serverErrors['mobile'] = 'This mobile number is already registered';
        }
        if (err.message.toLowerCase().contains('refer')) {
          _serverErrors['referredByPersonCode'] = err.message;
        }
      });
      _formKey.currentState!.validate();
      showSnack(context, err.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.existing;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _cancel,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () =>
            _saving ? null : _save(),
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () =>
            _saving ? null : _save(),
      },
      child: Form(
        key: _formKey,
        // Re-check fields as the user fixes them, once Save has been tried.
        autovalidateMode: _submitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: ListView(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
          ),
          children: [
            PageHeader(
              leading: IconButton(
                onPressed: _cancel,
                icon: const Icon(Icons.arrow_back),
              ),
              title: _isEdit ? 'Edit ${u!.displayCode}' : 'Register user',
              subtitle: _isEdit
                  ? u!.fullName
                  : 'Person code is generated automatically',
              actions: [
                OutlinedButton(
                  onPressed: _saving ? null : _cancel,
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check, size: 18),
                  label: Text(_saving ? 'Saving…' : 'Save'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _roleSection(),
            const SizedBox(height: 16),
            _twoColumns([
              SectionCard(
                title: 'Personal',
                icon: Icons.person_outline,
                child: _personal(),
              ),
              SectionCard(
                title: 'Contact & emergency',
                icon: Icons.call_outlined,
                child: _contact(),
              ),
            ]),
            const SizedBox(height: 16),
            _twoColumns([
              SectionCard(
                title: 'Address',
                icon: Icons.home_outlined,
                child: _address(),
              ),
              if (_role == Role.member)
                SectionCard(
                  title: 'Member details',
                  icon: Icons.favorite_border,
                  child: _memberOnly(),
                )
              else if (_role == Role.trainer)
                SectionCard(
                  title: 'Trainer details',
                  icon: Icons.fitness_center,
                  child: _trainerOnly(),
                )
              else
                const SizedBox.shrink(),
            ]),
          ],
        ),
      ),
    );
  }

  void _cancel() =>
      context.go(_isEdit ? '/users/${widget.existing!.personCode}' : '/users');

  Widget _twoColumns(List<Widget> children) {
    return LayoutBuilder(
      builder: (context, cons) {
        if (cons.maxWidth < 900) {
          return Column(
            children: [
              for (final w in children) ...[w, const SizedBox(height: 16)],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[0]),
              const SizedBox(width: 16),
              Expanded(
                child: children.length > 1
                    ? children[1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _roleSection() {
    return SectionCard(
      title: 'Role',
      icon: Icons.badge_outlined,
      trailing: _isEdit
          ? const Text(
              'Role cannot be changed',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            )
          : null,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<Role>(
          showSelectedIcon: false,
          segments: [
            for (final r in Role.values)
              ButtonSegment(value: r, label: Text(r.label)),
          ],
          selected: {_role},
          onSelectionChanged: _isEdit
              ? null
              : (s) => setState(() {
                  _role = s.first;
                  if (_role == Role.member) _applyRoleDefaults();
                }),
        ),
      ),
    );
  }

  /// Fields side by side; on phones (< 600px) they stack one below another.
  /// Decided by screen width (not LayoutBuilder) so IntrinsicHeight columns still work.
  Widget _row(List<Widget> children) {
    if (children.length > 1 && MediaQuery.sizeOf(context).width < 600) {
      return Column(
        children: [
          for (final w in children)
            Padding(padding: const EdgeInsets.only(bottom: 14), child: w),
        ],
      );
    }
    return _rowWide(children);
  }

  Widget _rowWide(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: children[i]),
        ],
      ],
    ),
  );

  Widget _field(
    String key,
    String label, {
    bool required = false,
    int? digits,
    int maxLen = 150,
    TextInputType? keyboard,
    String? Function(String v)? extra,
    String? hint,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: c(key),
      maxLines: maxLines,
      keyboardType: keyboard ?? (digits != null ? TextInputType.number : null),
      inputFormatters: [
        if (digits != null) FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(digits ?? maxLen),
      ],
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        hintText: hint,
      ),
      onChanged: (_) {
        if (_serverErrors.containsKey(key)) {
          setState(() => _serverErrors.remove(key));
        }
      },
      validator: (raw) {
        final v = (raw ?? '').trim();
        if (_serverErrors[key] != null) return _serverErrors[key];
        if (required && v.isEmpty) return 'Required';
        if (v.isNotEmpty && digits != null && v.length != digits) {
          return 'Must be $digits digits';
        }
        return v.isEmpty ? null : extra?.call(v);
      },
    );
  }

  Widget _dropdown<T>(
    String label,
    T? value,
    List<T> items,
    String Function(T) text,
    ValueChanged<T?> onChanged, {
    bool required = true,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: required ? '$label *' : label),
      items: [
        for (final i in items) DropdownMenuItem(value: i, child: Text(text(i))),
      ],
      onChanged: onChanged,
      validator: (v) => required && v == null ? 'Required' : null,
    );
  }

  Future<DateTime?> _pickDate(
    DateTime? initial, {
    required DateTime first,
    required DateTime last,
  }) => showDatePicker(
    context: context,
    initialDate: initial ?? DateTime(last.year - 25),
    firstDate: first,
    lastDate: last,
    initialEntryMode: DatePickerEntryMode.calendar,
  );

  Widget _dateField(
    String label,
    DateTime? value,
    VoidCallback onTap, {
    String? error,
    String? suffix,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(
          value == null ? 'Select' : '${_dateFmt.format(value)}${suffix ?? ''}',
          style: TextStyle(color: value == null ? AppColors.textMuted : null),
        ),
      ),
    );
  }

  int? get _age {
    if (_dob == null) return null;
    final now = DateTime.now();
    var a = now.year - _dob!.year;
    if (now.month < _dob!.month ||
        (now.month == _dob!.month && now.day < _dob!.day)) {
      a--;
    }
    return a;
  }

  Widget _personal() {
    final now = DateTime.now();
    return Column(
      children: [
        _row([
          _dropdown<NamePrefix>(
            'Prefix',
            _prefix,
            NamePrefix.values,
            (p) => p.label,
            (v) => setState(() => _prefix = v!),
          ),
          _dropdown<Gender>(
            'Gender',
            _gender,
            Gender.values,
            (g) => g.label,
            (v) => setState(() => _gender = v!),
          ),
        ]),
        _row([_field('name', 'Full name', required: true, maxLen: 100)]),
        _row([
          _dateField(
            'Date of birth *',
            _dob,
            () async {
              final d = await _pickDate(
                _dob,
                first: DateTime(1930),
                last: now.subtract(const Duration(days: 1)),
              );
              if (d != null) setState(() => _dob = d);
            },
            error: _submitted && _dob == null ? 'Required' : null,
            suffix: _age == null ? null : '  ·  $_age yrs',
          ),
          _dropdown<String>(
            'Blood group',
            _bloodGroup,
            bloodGroups,
            (b) => b,
            (v) => setState(() => _bloodGroup = v),
          ),
        ]),
        _row([
          _dateField('Joining date *', _joining, () async {
            final d = await _pickDate(
              _joining,
              first: DateTime(2000),
              last: DateTime(now.year + 1),
            );
            if (d != null) setState(() => _joining = d);
          }),
        ]),
      ],
    );
  }

  Widget _contact() {
    return Column(
      children: [
        _row([
          _field(
            'mobile',
            'Mobile',
            required: true,
            digits: 10,
            keyboard: TextInputType.phone,
          ),
        ]),
        _row([
          _field(
            'email',
            'Email',
            maxLen: 120,
            keyboard: TextInputType.emailAddress,
            extra: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)
                ? null
                : 'Invalid email',
          ),
        ]),
        const Padding(
          padding: EdgeInsets.only(bottom: 10, top: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Emergency contact',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ),
        _row([
          _field('emergencyContactName', 'Name', required: true, maxLen: 100),
          _field(
            'emergencyContactMobile',
            'Mobile',
            required: true,
            digits: 10,
            keyboard: TextInputType.phone,
          ),
        ]),
      ],
    );
  }

  Widget _address() {
    return Column(
      children: [
        _row([
          _field('doorNo', 'Door no', maxLen: 20),
          _field('landmark', 'Landmark', maxLen: 100),
        ]),
        _row([_field('addressLine1', 'Address line 1', required: true)]),
        _row([_field('addressLine2', 'Address line 2')]),
        _row([
          _field('city', 'City', required: true, maxLen: 60),
          _field('state', 'State', required: true, maxLen: 60),
          _field('pincode', 'Pincode', required: true, digits: 6),
        ]),
      ],
    );
  }

  Widget _memberOnly() {
    return Column(
      children: [
        _row([
          _field('occupation', 'Occupation', maxLen: 100),
          _field('organization', 'Organization'),
        ]),
        _row([
          _field(
            'sourceOfDiscovery',
            'How did you find us?',
            maxLines: 2,
            maxLen: 1000,
          ),
        ]),
        _row([
          _ReferrerField(
            controller: c('referredByPersonCode'),
            error: _serverErrors['referredByPersonCode'],
            onChanged: () =>
                setState(() => _serverErrors.remove('referredByPersonCode')),
          ),
          _field(
            'referredByName',
            'Referred by (name, if not a member)',
            maxLen: 100,
          ),
        ]),
      ],
    );
  }

  Widget _trainerOnly() {
    return Column(
      children: [
        _row([
          _field(
            'specialization',
            'Specialization',
            maxLen: 100,
            hint: 'e.g. Yoga, Strength, Zumba',
          ),
        ]),
      ],
    );
  }
}

/// Type a code / name / mobile and pick an existing user as referrer.
class _ReferrerField extends ConsumerStatefulWidget {
  const _ReferrerField({
    required this.controller,
    required this.onChanged,
    this.error,
  });
  final TextEditingController controller;
  final VoidCallback onChanged;
  final String? error;

  @override
  ConsumerState<_ReferrerField> createState() => _ReferrerFieldState();
}

class _ReferrerFieldState extends ConsumerState<_ReferrerField> {
  final _focus = FocusNode();
  late final _search = DebouncedSearch<User>(
    (q) async =>
        (await ref
                .read(usersRepositoryProvider)
                .list(query: q, role: Role.member, size: 8))
            .items,
  );

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<User>(
      textEditingController: widget.controller,
      focusNode: _focus,
      displayStringForOption: (u) => u.personCode,
      optionsBuilder: (v) => _search(v.text),
      onSelected: (_) => widget.onChanged(),
      fieldViewBuilder: (context, ctl, focus, onSubmit) => TextFormField(
        controller: ctl,
        focusNode: focus,
        onChanged: (_) => widget.onChanged(),
        decoration: InputDecoration(
          labelText: 'Referred by (member)',
          hintText: 'Code, name or mobile',
          errorText: widget.error,
          prefixIcon: const Icon(Icons.search, size: 18),
        ),
      ),
      optionsViewBuilder: (context, onSelect, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360, maxHeight: 280),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final u in options)
                  ListTile(
                    dense: true,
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
