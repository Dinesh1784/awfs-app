import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/format.dart';
import '../billing/models/billing.dart';
import '../users/models/user.dart' show PageResult;

class ExpiringRow {
  ExpiringRow.fromJson(Map<String, dynamic> j)
    : personCode = j['personCode'],
      displayCode = j['displayCode'],
      name = j['name'],
      mobile = j['mobile'],
      photoId = j['photoId'],
      programName = j['programName'],
      programColor = j['programColor'],
      planId = j['planId'],
      endDate = toDate(j['endDate'])!,
      daysLeft = j['daysLeft'];
  final String personCode,
      displayCode,
      name,
      mobile,
      programName,
      programColor,
      planId;
  final String? photoId;
  final DateTime endDate;
  final int daysLeft;
}

class LapsedRow {
  LapsedRow.fromJson(Map<String, dynamic> j)
    : personCode = j['personCode'],
      displayCode = j['displayCode'],
      name = j['name'],
      mobile = j['mobile'],
      photoId = j['photoId'],
      programName = j['programName'],
      endedOn = toDate(j['endedOn'])!,
      daysAgo = j['daysAgo'];
  final String personCode, displayCode, name, mobile, programName;
  final String? photoId;
  final DateTime endedOn;
  final int daysAgo;
}

class MonthTotal {
  MonthTotal.fromJson(Map<String, dynamic> j)
    : month = j['month'],
      billed = toD(j['billed']),
      collected = toD(j['collected']);
  final int month;
  final double billed, collected;
}

class Dashboard {
  Dashboard.fromJson(Map<String, dynamic> j)
    : activeMembers = j['activeMembers'],
      membersWithActiveMembership = j['membersWithActiveMembership'],
      newMembersThisMonth = j['newMembersThisMonth'],
      expiringCount = j['expiringCount'],
      lapsedCount = j['lapsedCount'],
      thisMonth = InvoiceStats.fromJson(j['thisMonth']),
      year = j['year'],
      monthly = (j['monthly'] as List)
          .map((e) => MonthTotal.fromJson(e))
          .toList(),
      expiring = (j['expiring'] as List)
          .map((e) => ExpiringRow.fromJson(e))
          .toList(),
      lapsed = (j['lapsed'] as List).map((e) => LapsedRow.fromJson(e)).toList();
  final int activeMembers,
      membersWithActiveMembership,
      newMembersThisMonth,
      expiringCount,
      lapsedCount,
      year;
  final InvoiceStats thisMonth;
  final List<MonthTotal> monthly;
  final List<ExpiringRow> expiring;
  final List<LapsedRow> lapsed;
}

final dashboardRepositoryProvider = Provider(
  (ref) => DashboardRepository(ref.watch(dioProvider)),
);

class DashboardRepository {
  DashboardRepository(this._dio);
  final Dio _dio;

  Future<Dashboard> load(int? year) async {
    try {
      final r = await _dio.get('/dashboard', queryParameters: {'year': ?year});
      return Dashboard.fromJson(r.data);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<PageResult<ExpiringRow>> expiring({
    String q = '',
    int page = 0,
    int size = 15,
  }) => _page('/dashboard/expiring', q, page, size, ExpiringRow.fromJson);

  Future<PageResult<LapsedRow>> lapsed({
    String q = '',
    int page = 0,
    int size = 15,
  }) => _page('/dashboard/lapsed', q, page, size, LapsedRow.fromJson);

  Future<PageResult<T>> _page<T>(
    String path,
    String q,
    int page,
    int size,
    T Function(Map<String, dynamic>) f,
  ) async {
    try {
      final r = await _dio.get(
        path,
        queryParameters: {
          'page': page,
          'size': size,
          if (q.trim().isNotEmpty) 'q': q.trim(),
        },
      );
      return PageResult.fromJson(r.data, f);
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}

class DashboardYear extends Notifier<int?> {
  @override
  int? build() => null; // null = current year
  void set(int y) => state = y;
}

final dashboardYearProvider = NotifierProvider<DashboardYear, int?>(
  DashboardYear.new,
);

final dashboardProvider = FutureProvider.autoDispose<Dashboard>(
  (ref) => ref
      .watch(dashboardRepositoryProvider)
      .load(ref.watch(dashboardYearProvider)),
);
