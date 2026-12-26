import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../users/models/user.dart' show PageResult;
import '../models/billing.dart';

final billingRepositoryProvider = Provider(
  (ref) => BillingRepository(ref.watch(dioProvider)),
);

class BillingRepository {
  BillingRepository(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<Quote> preview(Map<String, dynamic> sale) => _call(
    () async =>
        Quote.fromJson((await _dio.post('/sales/preview', data: sale)).data),
  );

  Future<Invoice> sell(Map<String, dynamic> sale) => _call(
    () async => Invoice.fromJson((await _dio.post('/sales', data: sale)).data),
  );

  Future<PageResult<Invoice>> invoices({
    String q = '',
    bool? paid,
    bool? cancelled,
    InvoicePeriod? period,
    int page = 0,
    int size = 15,
  }) => _call(() async {
    final r = await _dio.get(
      '/invoices',
      queryParameters: {
        ...?period?.params(),
        'page': page,
        'size': size,
        if (q.trim().isNotEmpty) 'q': q.trim(),
        'paid': ?paid,
        if (cancelled != null) 'status': cancelled ? 'CANCELLED' : 'ACTIVE',
      },
    );
    return PageResult.fromJson(r.data, Invoice.fromJson);
  });

  Future<InvoiceStats> invoiceStats(InvoicePeriod period) => _call(
    () async => InvoiceStats.fromJson(
      (await _dio.get(
        '/invoices/stats',
        queryParameters: period.params(),
      )).data,
    ),
  );

  /// Download link for the filtered list as CSV (opened in the browser / default app).
  static Uri exportUrl({
    String q = '',
    bool? paid,
    bool? cancelled,
    required InvoicePeriod period,
  }) => Uri.parse('${AppConfig.apiBaseUrl}/invoices/export.csv').replace(
    queryParameters: {
      for (final e in period.params().entries) e.key: '${e.value}',
      if (q.trim().isNotEmpty) 'q': q.trim(),
      if (paid != null) 'paid': '$paid',
      if (cancelled != null) 'status': cancelled ? 'CANCELLED' : 'ACTIVE',
    },
  );

  Future<Invoice> invoice(String no) => _call(
    () async => Invoice.fromJson((await _dio.get('/invoices/$no')).data),
  );

  Future<Invoice> setPayment(
    String no,
    bool paid,
    PaymentMode? mode,
    String? note,
  ) => _call(
    () async => Invoice.fromJson(
      (await _dio.patch(
        '/invoices/$no/payment',
        data: {'paid': paid, 'paymentMode': mode?.api, 'paymentNote': note},
      )).data,
    ),
  );

  Future<Invoice> cancel(String no) => _call(
    () async =>
        Invoice.fromJson((await _dio.post('/invoices/$no/cancel')).data),
  );

  Future<PageResult<Membership>> memberships(
    String code, {
    int page = 0,
    int size = 15,
  }) => _call(
    () async => PageResult.fromJson(
      (await _dio.get(
        '/users/$code/memberships',
        queryParameters: {'page': page, 'size': size},
      )).data,
      Membership.fromJson,
    ),
  );

  Future<MembershipSummary> membershipSummary(String code) => _call(
    () async => MembershipSummary.fromJson(
      (await _dio.get('/users/$code/memberships/summary')).data,
    ),
  );

  Future<List<Coupon>> coupons() => _call(
    () async => ((await _dio.get('/coupons')).data as List)
        .map((e) => Coupon.fromJson(e))
        .toList(),
  );

  Future<void> saveCoupon(String? existingCode, Map<String, dynamic> body) =>
      _call(
        () => existingCode == null
            ? _dio.post('/coupons', data: body)
            : _dio.put('/coupons/$existingCode', data: body),
      );

  Future<void> setCouponActive(String code, bool active) => _call(
    () => _dio.patch('/coupons/$code/status', data: {'active': active}),
  );
}
