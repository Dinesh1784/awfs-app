import 'package:awfs_app/core/router.dart';
import 'package:awfs_app/core/theme/app_theme.dart';
import 'package:awfs_app/features/billing/data/billing_repository.dart';
import 'package:awfs_app/features/billing/models/billing.dart';
import 'package:awfs_app/features/dashboard/dashboard_data.dart';
import 'package:awfs_app/features/programs/data/programs_repository.dart';
import 'package:awfs_app/features/programs/models/program.dart';
import 'package:awfs_app/features/users/data/users_repository.dart';
import 'package:awfs_app/features/users/models/user.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Renders every Users screen at common device sizes and fails on any layout
/// overflow (the red/yellow stripes and console errors in Chrome).
final _user = User.fromJson({
  'role': 'MEMBER', 'personCode': '26A034', 'displayCode': 'MEM-26A034', 'namePrefix': 'MS',
  'name': 'Harini Sekar Venkataraman Subramanian', 'gender': 'FEMALE', 'bloodGroup': 'B+',
  'dateOfBirth': '1996-03-14', 'age': 30, 'mobile': '9555012345', 'email': 'harini.long.email@example.com',
  'addressLine1': '14 Lake View Road', 'city': 'Chennai', 'state': 'Tamil Nadu', 'pincode': '600040',
  'emergencyContactName': 'Sekar', 'emergencyContactMobile': '9000011111', 'joiningDate': '2026-12-21',
  'status': 'ACTIVE', 'occupation': 'Architect', 'referredByPersonCode': '26A008',
  'hasPhoto': false, 'updatedAt': '2026-12-21T10:00:00',
});

class _FakeRepo extends UsersRepository {
  _FakeRepo() : super(Dio());
  @override
  Future<UserStats> stats() async => UserStats(1234, 1100, 34, 100, 12);
  @override
  Future<PageResult<User>> list({String query = '', Role? role, UserStatus? status, int page = 0, int size = 15}) async =>
      PageResult(List.filled(5, _user), 0, 3, 40);
  @override
  Future<User> get(String code) async => _user;
  @override
  Future<List<PhotoInfo>> photos(String code) async => [];
  @override
  Future<void> uploadPhoto(String code, Uint8List bytes, String fileName) async {}
}

class _FakePrograms extends ProgramsRepository {
  _FakePrograms() : super(Dio());
  @override
  Future<List<Program>> list() async => [
        Program.fromJson({
          'id': 'p1', 'name': 'Personal Training Premium Programme', 'description': 'One-to-one sessions with a trainer',
          'color': 'ROSE', 'isDefault': true, 'requiresTrainer': true, 'active': true,
          'plans': [
            {'id': 'a', 'durationType': 'MONTHLY', 'price': 1200, 'active': true},
            {'id': 'b', 'durationType': 'ANNUAL', 'price': 12345678.50, 'active': true},
          ],
        }),
        Program.fromJson({
          'id': 'p2', 'name': 'Yoga', 'color': 'TEAL', 'isDefault': false, 'requiresTrainer': false,
          'active': false, 'plans': [],
        }),
      ];
}

final _invJson = {
  'invoiceNo': 'INV-2026-1797864516', 'memberCode': '26A034', 'memberDisplayCode': 'MEM-26A034',
  'memberName': 'Harini Sekar Venkataraman Subramanian', 'memberMobile': '9555012345',
  'items': [
    {'programName': 'Personal Training Premium Programme', 'programColor': 'ROSE', 'durationType': 'HALF_YEARLY',
     'startDate': '2026-12-21', 'endDate': '2027-06-20', 'trainerCode': '26A004', 'trainerName': 'Radhika Iyer',
     'amount': 12345678.5, 'couponCode': 'NEWYEAR26', 'discount': 1234.5, 'lineTotal': 12344444},
  ],
  'subtotal': 12344444, 'couponCode': 'BIGSAVE', 'couponDiscount': 500, 'manualDiscount': 100,
  'manualDiscountReason': 'Festival offer for long-time member', 'total': 12343844, 'paid': true,
  'paidOn': '2026-12-21', 'paymentMode': 'UPI', 'paymentNote': 'UPI ref 123456789012', 'status': 'ACTIVE',
  'createdAt': '2026-12-21T10:00:00',
};

class _FakeBilling extends BillingRepository {
  _FakeBilling() : super(Dio());
  @override
  Future<PageResult<Invoice>> invoices(
          {String q = '', bool? paid, bool? cancelled, InvoicePeriod? period, int page = 0, int size = 15}) async =>
      PageResult(List.filled(3, Invoice.fromJson(_invJson)), 0, 2, 30);
  @override
  Future<InvoiceStats> invoiceStats(InvoicePeriod period) async => InvoiceStats.fromJson({
        'invoices': 1234, 'billed': 12345678.5, 'collected': 11345678.5, 'pending': 987654,
        'allTimePending': 12987654, 'allTimeUnpaidCount': 5600,
      });
  @override
  Future<Invoice> invoice(String no) async => Invoice.fromJson(_invJson);
  static final _m = Membership.fromJson({
        'programName': 'Personal Training Premium Programme', 'programColor': 'ROSE', 'durationType': 'HALF_YEARLY',
        'startDate': '2026-12-21', 'endDate': '2027-06-20', 'price': 12345678.5, 'state': 'ACTIVE',
        'invoiceNo': 'INV-2026-1797864516', 'paid': false, 'daysLeft': 182,
      });
  @override
  Future<PageResult<Membership>> memberships(String code, {int page = 0, int size = 15}) async =>
      PageResult(List.filled(5, _m), 0, 4, 60);
  @override
  Future<MembershipSummary> membershipSummary(String code) async => MembershipSummary.fromJson({
        'current': [for (var i = 0; i < 2; i++) {
          'programName': 'Personal Training Premium Programme', 'programColor': 'ROSE', 'durationType': 'HALF_YEARLY',
          'startDate': '2026-12-21', 'endDate': '2027-06-20', 'price': 12345678.5, 'state': 'ACTIVE',
          'invoiceNo': 'INV-2026-1797864516', 'paid': false, 'daysLeft': 182}],
        'recentPast': [for (var i = 0; i < 3; i++) {
          'programName': 'Gym', 'programColor': 'VIOLET', 'durationType': 'MONTHLY',
          'startDate': '2026-01-01', 'endDate': '2026-01-31', 'price': 1200, 'state': 'EXPIRED',
          'invoiceNo': 'INV-2026-1797864517', 'paid': true, 'daysLeft': 0}],
        'total': 60,
      });
  @override
  Future<List<Coupon>> coupons() async => [
        Coupon.fromJson({
          'code': 'NEWYEAR2026SPECIAL', 'description': 'New year offer for all new members joining in January',
          'scope': 'PROGRAM', 'programName': 'Personal Training Premium Programme', 'discountType': 'PERCENT',
          'discountValue': 12.5, 'maxDiscount': 1000, 'minAmount': 1200, 'validFrom': '2026-12-01',
          'validTo': '2027-01-31', 'usageLimit': 100, 'usedCount': 100, 'active': true,
        }),
      ];
  @override
  Future<Quote> preview(Map<String, dynamic> sale) async => Quote.fromJson({
        'lines': [
          {'programName': 'Gym', 'durationType': 'MONTHLY', 'startDate': '2026-12-21', 'endDate': '2027-01-20',
           'amount': 1200, 'couponCode': 'GYM10', 'discount': 120, 'lineTotal': 1080},
        ],
        'subtotal': 1080, 'invoiceCouponCode': 'NEW500', 'couponDiscount': 500, 'manualDiscount': 80, 'total': 500,
      });
}

class _FakeDashboard extends DashboardRepository {
  _FakeDashboard() : super(Dio());
  @override
  Future<PageResult<ExpiringRow>> expiring({String q = '', int page = 0, int size = 15}) async =>
      PageResult((await load(null)).expiring, 0, 53, 789);
  @override
  Future<PageResult<LapsedRow>> lapsed({String q = '', int page = 0, int size = 15}) async =>
      PageResult((await load(null)).lapsed, 0, 22, 321);
  @override
  Future<Dashboard> load(int? year) async => Dashboard.fromJson({
        'activeMembers': 12345, 'membersWithActiveMembership': 12000, 'newMembersThisMonth': 456,
        'expiringCount': 789, 'lapsedCount': 321, 'year': 2026,
        'thisMonth': {'invoices': 1, 'billed': 12345678.5, 'collected': 11345678.5, 'pending': 98765,
          'allTimePending': 12987654, 'allTimeUnpaidCount': 5600},
        'monthly': [for (var m = 1; m <= 12; m++) {'month': m, 'billed': m * 123456.0, 'collected': m * 100000.0}],
        'expiring': [for (var i = 0; i < 3; i++) {
          'personCode': '26A034', 'displayCode': 'MEM-26A034', 'name': 'Harini Sekar Venkataraman Subramanian',
          'mobile': '9555012345', 'photoId': null, 'programName': 'Personal Training Premium Programme',
          'programColor': 'ROSE', 'planId': 'x', 'endDate': '2026-12-23', 'daysLeft': i + 1}],
        'lapsed': [for (var i = 0; i < 3; i++) {
          'personCode': '26A022', 'displayCode': 'MEM-26A022', 'name': 'Aishwarya Murugan Krishnamoorthy',
          'mobile': '9800000000', 'photoId': null, 'programName': 'Personal Training Premium Programme',
          'endedOn': '2026-11-30', 'daysAgo': 21}],
      });
}

const sizes = {
  'iPhone SE': Size(375, 667),
  'Pixel 7': Size(412, 915),
  'Galaxy Fold (folded)': Size(344, 882),
  'iPad Mini': Size(768, 1024),
  'iPad Air': Size(820, 1180),
  'Surface Pro': Size(912, 1368),
  'iPad Pro': Size(1024, 1366),
  'Laptop': Size(1280, 800),
  'Desktop': Size(1920, 1080),
};

const routes = ['/dashboard', '/members/expiring', '/members/lapsed', '/users/26A034/memberships', '/invoices', '/invoices/INV-2026-1797864516', '/coupons', '/sales/new?member=26A034', '/plans', '/users', '/users/new', '/users/26A034', '/users/26A034/edit'];

/// Use the real Inter font (taller than the default test font) so overflows match the browser.
Future<void> _loadInter() async {
  final loader = FontLoader('Inter')..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
  await loader.load();
}

void main() {
  setUpAll(_loadInter);

  for (final s in sizes.entries) {
    for (final r in routes) {
      testWidgets('${s.key} ${s.value.width.toInt()}px $r', (tester) async {
        tester.view.physicalSize = s.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        appRouter.go(r);
        await tester.pumpWidget(ProviderScope(
          overrides: [
            usersRepositoryProvider.overrideWithValue(_FakeRepo()),
            programsRepositoryProvider.overrideWithValue(_FakePrograms()),
            billingRepositoryProvider.overrideWithValue(_FakeBilling()),
            dashboardRepositoryProvider.overrideWithValue(_FakeDashboard()),
          ],
          child: MaterialApp.router(theme: AppTheme.light(), routerConfig: appRouter),
        ));
        await tester.pumpAndSettle();
        // Scroll to the bottom so lower sections are laid out too.
        final scrollable = find.byType(Scrollable);
        if (scrollable.evaluate().isNotEmpty) {
          await tester.drag(scrollable.first, const Offset(0, -3000));
          await tester.pumpAndSettle();
        }
      });
    }
  }
}
