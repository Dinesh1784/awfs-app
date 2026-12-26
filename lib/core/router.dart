import 'package:go_router/go_router.dart';

import '../features/billing/screens/coupons_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/dashboard/member_list_screen.dart';
import '../features/billing/screens/invoice_detail_screen.dart';
import '../features/billing/screens/invoices_screen.dart';
import '../features/billing/screens/membership_history_screen.dart';
import '../features/billing/screens/sale_screen.dart';
import '../features/programs/screens/programs_screen.dart';
import '../features/users/screens/user_detail_screen.dart';
import '../features/users/screens/user_form_screen.dart';
import '../features/users/screens/users_list_screen.dart';
import 'layout/app_shell.dart';

final appRouter = GoRouter(
  initialLocation: '/dashboard',
  routes: [
    ShellRoute(
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(path: '/', redirect: (_, _) => '/dashboard'),
        GoRoute(path: '/dashboard', builder: (_, _) => const DashboardScreen()),
        GoRoute(
          path: '/members/expiring',
          builder: (_, _) =>
              const MemberListScreen(kind: MemberListKind.expiring),
        ),
        GoRoute(
          path: '/members/lapsed',
          builder: (_, _) =>
              const MemberListScreen(kind: MemberListKind.lapsed),
        ),
        GoRoute(path: '/plans', builder: (_, _) => const ProgramsScreen()),
        GoRoute(path: '/coupons', builder: (_, _) => const CouponsScreen()),
        GoRoute(
          path: '/sales/new',
          builder: (_, s) => SaleScreen(
            memberCode: s.uri.queryParameters['member'],
            planId: s.uri.queryParameters['plan'],
          ),
        ),
        GoRoute(
          path: '/invoices',
          builder: (_, _) => const InvoicesScreen(),
          routes: [
            GoRoute(
              path: ':no',
              builder: (_, s) =>
                  InvoiceDetailScreen(invoiceNo: s.pathParameters['no']!),
            ),
          ],
        ),
        GoRoute(
          path: '/users',
          builder: (_, _) => const UsersListScreen(),
          routes: [
            GoRoute(path: 'new', builder: (_, _) => const UserFormScreen()),
            GoRoute(
              path: ':code',
              builder: (_, s) =>
                  UserDetailScreen(code: s.pathParameters['code']!),
              routes: [
                GoRoute(
                  path: 'edit',
                  builder: (_, s) =>
                      UserFormScreen(code: s.pathParameters['code']),
                ),
                GoRoute(
                  path: 'memberships',
                  builder: (_, s) =>
                      MembershipHistoryScreen(code: s.pathParameters['code']!),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);
