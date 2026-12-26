import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/debouncer.dart';
import '../../core/layout/app_shell.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../users/models/user.dart' show PageResult;
import 'dashboard_data.dart';
import 'member_rows.dart';

enum MemberListKind { expiring, lapsed }

/// Full paged list behind a Dashboard card ("View all").
class MemberListScreen extends ConsumerStatefulWidget {
  const MemberListScreen({super.key, required this.kind});
  final MemberListKind kind;

  @override
  ConsumerState<MemberListScreen> createState() => _MemberListScreenState();
}

class _MemberListScreenState extends ConsumerState<MemberListScreen> {
  final _search = TextEditingController();
  final _debounce = Debouncer();
  String _q = '';
  int _page = 0;
  late Future<PageResult<Object>> _future = _load();

  bool get _expiring => widget.kind == MemberListKind.expiring;

  Future<PageResult<Object>> _load() {
    final repo = ref.read(dashboardRepositoryProvider);
    return _expiring
        ? repo.expiring(q: _q, page: _page)
        : repo.lapsed(q: _q, page: _page);
  }

  void _reload() => setState(() => _future = _load());

  @override
  void dispose() {
    _debounce.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return ListView(
      padding: EdgeInsets.all(narrow ? 16 : 28),
      children: [
        PageHeader(
          leading: IconButton(
            onPressed: () => context.go('/dashboard'),
            icon: const Icon(Icons.arrow_back),
          ),
          title: _expiring ? 'Expiring in 7 days' : 'Lapsed members',
          subtitle: _expiring
              ? 'Memberships ending soon with no renewal yet'
              : 'Last membership ended in the past 60 days, not renewed',
        ),
        const SizedBox(height: 24),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: TextField(
                      controller: _search,
                      decoration: const InputDecoration(
                        hintText: 'Name, code or mobile',
                        prefixIcon: Icon(Icons.search, size: 20),
                        fillColor: AppColors.background,
                      ),
                      onChanged: (t) => _debounce.run(t, (v) {
                        _q = v;
                        _page = 0;
                        _reload();
                      }),
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              FutureBuilder<PageResult<Object>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Text(ApiException.from(snap.error!).message),
                          TextButton(
                            onPressed: _reload,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    );
                  }
                  final p = snap.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (p.items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(48),
                          child: Center(
                            child: Text(
                              'Nobody here',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                          ),
                        )
                      else
                        for (final r in p.items)
                          r is ExpiringRow
                              ? ExpiringTile(
                                  r,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                )
                              : LapsedTile(
                                  r as LapsedRow,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                ),
                      const Divider(height: 1),
                      Pager(
                        page: p.page,
                        totalPages: p.totalPages,
                        totalElements: p.totalElements,
                        noun: 'members',
                        onPage: (n) {
                          _page = n;
                          _reload();
                        },
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
