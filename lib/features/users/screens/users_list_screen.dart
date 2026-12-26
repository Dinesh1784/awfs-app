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
import '../models/user.dart';
import '../providers/users_providers.dart';
import '../widgets/user_widgets.dart';

final _dateFmt = DateFormat('dd MMM yyyy');

class UsersListScreen extends ConsumerStatefulWidget {
  const UsersListScreen({super.key});

  @override
  ConsumerState<UsersListScreen> createState() => _UsersListScreenState();
}

class _UsersListScreenState extends ConsumerState<UsersListScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _debounce = Debouncer();

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(usersQueryProvider).text;
  }

  @override
  void dispose() {
    _debounce.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce.run(v, ref.read(usersQueryProvider.notifier).setText);
    setState(() {}); // show/hide the clear button
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _searchFocus.requestFocus(),
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): () =>
            _searchFocus.requestFocus(),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
            context.go('/users/new'),
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true): () =>
            context.go('/users/new'),
      },
      child: Focus(
        autofocus: true,
        child: ListView(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
          ),
          children: [
            PageHeader(
              title: 'Users',
              subtitle: 'Members, staff and trainers',
              actions: [
                FilledButton.icon(
                  onPressed: () => context.go('/users/new'),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Register'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const _StatsRow(),
            const SizedBox(height: 24),
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(padding: const EdgeInsets.all(16), child: _filters()),
                  const Divider(height: 1),
                  const _UsersTable(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filters() {
    final q = ref.watch(usersQueryProvider);
    final n = ref.read(usersQueryProvider.notifier);
    final searching = q.text.trim().isNotEmpty;
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: TextField(
            controller: _search,
            focusNode: _searchFocus,
            onChanged: _onSearch,
            decoration: InputDecoration(
              hintText: 'Search mobile, last 4 digits, code or name',
              prefixIcon: const Icon(Icons.search, size: 20),
              fillColor: AppColors.background,
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _search.clear();
                        _onSearch('');
                      },
                    ),
            ),
          ),
        ),
        _Segmented<Role?>(
          value: q.role,
          options: const {
            null: 'All',
            Role.member: 'Members',
            Role.staff: 'Staff',
            Role.trainer: 'Trainers',
          },
          onChanged: n.setRole,
        ),
        // Search returns all statuses (backend), so the status filter applies only when not searching.
        Opacity(
          opacity: searching ? 0.4 : 1,
          child: IgnorePointer(
            ignoring: searching,
            child: _Segmented<UserStatus?>(
              value: q.status,
              options: const {
                null: 'Any status',
                UserStatus.active: 'Active',
                UserStatus.inactive: 'Inactive',
              },
              onChanged: n.setStatus,
            ),
          ),
        ),
      ],
    );
  }
}

class _Segmented<T> extends StatelessWidget {
  const _Segmented({
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: _bar(),
    );
  }

  Widget _bar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in options.entries)
            InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => onChanged(e.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: e.key == value ? AppColors.primaryGradient : null,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  e.value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: e.key == value ? Colors.white : AppColors.textMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatsRow extends ConsumerWidget {
  const _StatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(userStatsProvider);
    String v(int Function(UserStats s) f) => stats.when(
      data: (s) => '${f(s)}',
      loading: () => '–',
      error: (_, _) => '!',
    );
    final cards = [
      StatCard(
        label: 'Total users',
        value: v((s) => s.total),
        icon: Icons.groups_outlined,
        pastel: Pastel.violet,
      ),
      StatCard(
        label: 'Members',
        value: v((s) => s.members),
        icon: Icons.favorite_border,
        pastel: Pastel.rose,
      ),
      StatCard(
        label: 'Staff',
        value: v((s) => s.staff),
        icon: Icons.badge_outlined,
        pastel: Pastel.teal,
      ),
      StatCard(
        label: 'Trainers',
        value: v((s) => s.trainers),
        icon: Icons.fitness_center,
        pastel: Pastel.amber,
      ),
      StatCard(
        label: 'Inactive',
        value: v((s) => s.inactive),
        icon: Icons.pause_circle_outline,
        pastel: Pastel.grey,
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final perRow = c.maxWidth > 1100 ? 5 : (c.maxWidth > 650 ? 3 : 2);
        final w = (c.maxWidth - 16 * (perRow - 1)) / perRow;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [for (final card in cards) SizedBox(width: w, child: card)],
        );
      },
    );
  }
}

class _UsersTable extends ConsumerWidget {
  const _UsersTable();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageAsync = ref.watch(usersPageProvider);
    return pageAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => _Message(
        icon: Icons.cloud_off,
        text: ApiException.from(e).message,
        action: TextButton(
          onPressed: () => ref.invalidate(usersPageProvider),
          child: const Text('Retry'),
        ),
      ),
      data: (page) {
        if (page.items.isEmpty) {
          return const _Message(
            icon: Icons.person_search_outlined,
            text: 'No users found',
          );
        }
        // Table needs room for 6 columns; below that use compact cards.
        final wide = MediaQuery.sizeOf(context).width >= 1200;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide) const _HeaderRow(),
            for (final u in page.items) wide ? _UserRow(u) : _UserCardTile(u),
            Pager(
              page: page.page,
              totalPages: page.totalPages,
              totalElements: page.totalElements,
              noun: 'users',
              onPage: ref.read(usersQueryProvider.notifier).setPage,
            ),
          ],
        );
      },
    );
  }
}

const _cols = [3, 4, 2, 2, 2, 2];

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();
  @override
  Widget build(BuildContext context) {
    const labels = ['CODE', 'NAME', 'MOBILE', 'ROLE', 'STATUS', 'JOINED'];
    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              flex: _cols[i],
              child: Text(
                labels[i],
                style: const TextStyle(
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow(this.u);
  final User u;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: u.isActive ? 1 : 0.55,
      child: InkWell(
        onTap: () => context.go('/users/${u.personCode}'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: _cols[0],
                child: Text(
                  u.displayCode,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Expanded(
                flex: _cols[1],
                child: Row(
                  children: [
                    UserAvatar(u),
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
                          if (u.email != null)
                            Text(
                              u.email!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(flex: _cols[2], child: Text(u.mobile)),
              Expanded(
                flex: _cols[3],
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RoleBadge(u.role),
                ),
              ),
              Expanded(
                flex: _cols[4],
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StatusBadge(u.status),
                ),
              ),
              Expanded(
                flex: _cols[5],
                child: Text(
                  _dateFmt.format(u.joiningDate),
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserCardTile extends StatelessWidget {
  const _UserCardTile(this.u);
  final User u;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: u.isActive ? 1 : 0.55,
      child: ListRow(
        onTap: () => context.go('/users/${u.personCode}'),
        leading: UserAvatar(u, size: 40),
        title: Text(
          u.fullName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${u.displayCode} · ${u.mobile}'),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            RoleBadge(u.role),
            const SizedBox(height: 4),
            StatusBadge(u.status),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(color: AppColors.textMuted)),
          ?action,
        ],
      ),
    );
  }
}
