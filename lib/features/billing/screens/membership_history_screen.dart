import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/layout/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../../users/providers/users_providers.dart';
import '../providers/billing_providers.dart';
import '../widgets/memberships_card.dart';

/// Full, paged membership history of one member (newest first).
class MembershipHistoryScreen extends ConsumerStatefulWidget {
  const MembershipHistoryScreen({super.key, required this.code});
  final String code;

  @override
  ConsumerState<MembershipHistoryScreen> createState() =>
      _MembershipHistoryScreenState();
}

class _MembershipHistoryScreenState
    extends ConsumerState<MembershipHistoryScreen> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final user = ref.watch(userProvider(widget.code)).value;
    return ListView(
      padding: EdgeInsets.all(narrow ? 16 : 28),
      children: [
        PageHeader(
          leading: IconButton(
            onPressed: () => context.go('/users/${widget.code}'),
            icon: const Icon(Icons.arrow_back),
          ),
          title: 'Membership history',
          subtitle: user == null
              ? widget.code
              : '${user.fullName} · ${user.displayCode}',
        ),
        const SizedBox(height: 24),
        Card(
          child: ref
              .watch(membershipHistoryProvider((widget.code, _page)))
              .when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(ApiException.from(e).message),
                ),
                data: (p) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (p.items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(
                          child: Text(
                            'No memberships',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: Column(
                          children: [for (final m in p.items) MembershipRow(m)],
                        ),
                      ),
                    const Divider(height: 1),
                    Pager(
                      page: p.page,
                      totalPages: p.totalPages,
                      totalElements: p.totalElements,
                      noun: 'memberships',
                      onPage: (n) => setState(() => _page = n),
                    ),
                  ],
                ),
              ),
        ),
      ],
    );
  }
}
