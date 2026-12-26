import '../../../core/format.dart';
import '../../../core/theme/app_colors.dart';
import '../../programs/models/program.dart';

enum PaymentMode {
  cash('CASH', 'Cash'),
  upi('UPI', 'UPI'),
  card('CARD', 'Card'),
  other('OTHER', 'Other');

  const PaymentMode(this.api, this.label);
  final String api;
  final String label;
  static PaymentMode? fromApi(String? v) =>
      v == null ? null : values.firstWhere((e) => e.api == v);
}

class InvoiceLine {
  InvoiceLine.fromJson(Map<String, dynamic> j)
    : programName = j['programName'],
      programColor = j['programColor'],
      durationType = DurationType.fromApi(j['durationType']),
      startDate = toDate(j['startDate'])!,
      endDate = toDate(j['endDate'])!,
      trainerCode = j['trainerCode'],
      trainerName = j['trainerName'],
      amount = toD(j['amount']),
      couponCode = j['couponCode'],
      discount = toD(j['discount']),
      lineTotal = toD(j['lineTotal']);

  final String programName;
  final String programColor;
  final DurationType durationType;
  final DateTime startDate;
  final DateTime endDate;
  final String? trainerCode;
  final String? trainerName;
  final double amount;
  final String? couponCode;
  final double discount;
  final double lineTotal;

  Pastel get pastel => programPastel(programColor);
}

class Invoice {
  Invoice.fromJson(Map<String, dynamic> j)
    : invoiceNo = j['invoiceNo'],
      memberCode = j['memberCode'],
      memberDisplayCode = j['memberDisplayCode'],
      memberName = j['memberName'],
      memberMobile = j['memberMobile'],
      items = (j['items'] as List).map((e) => InvoiceLine.fromJson(e)).toList(),
      subtotal = toD(j['subtotal']),
      couponCode = j['couponCode'],
      couponDiscount = toD(j['couponDiscount']),
      manualDiscount = toD(j['manualDiscount']),
      manualDiscountReason = j['manualDiscountReason'],
      total = toD(j['total']),
      paid = j['paid'],
      paidOn = toDate(j['paidOn']),
      paymentMode = PaymentMode.fromApi(j['paymentMode']),
      paymentNote = j['paymentNote'],
      cancelled = j['status'] == 'CANCELLED',
      createdAt = DateTime.parse(j['createdAt']);

  final String invoiceNo;
  final String memberCode;
  final String memberDisplayCode;
  final String memberName;
  final String memberMobile;
  final List<InvoiceLine> items;
  final double subtotal;
  final String? couponCode;
  final double couponDiscount;
  final double manualDiscount;
  final String? manualDiscountReason;
  final double total;
  final bool paid;
  final DateTime? paidOn;
  final PaymentMode? paymentMode;
  final String? paymentNote;
  final bool cancelled;
  final DateTime createdAt;

  double get lineDiscounts => items.fold(0, (s, l) => s + l.discount);
}

class InvoiceStats {
  InvoiceStats.fromJson(Map<String, dynamic> j)
    : invoices = j['invoices'],
      billed = toD(j['billed']),
      collected = toD(j['collected']),
      pending = toD(j['pending']),
      allTimePending = toD(j['allTimePending']),
      allTimeUnpaidCount = j['allTimeUnpaidCount'];
  final int invoices;
  final double billed;

  /// Money received in the period (by payment date).
  final double collected;

  /// Unpaid amount of invoices created in the period.
  final double pending;
  final double allTimePending;
  final int allTimeUnpaidCount;
}

enum PeriodKind { thisMonth, lastMonth, thisYear, custom, all }

/// Date range for invoice lists and totals. Dates are inclusive; local machine date.
class InvoicePeriod {
  const InvoicePeriod(this.kind, [this.customFrom, this.customTo]);
  final PeriodKind kind;
  final DateTime? customFrom;
  final DateTime? customTo;

  static String label(PeriodKind k) => switch (k) {
    PeriodKind.thisMonth => 'This month',
    PeriodKind.lastMonth => 'Last month',
    PeriodKind.thisYear => 'This year',
    PeriodKind.custom => 'Custom',
    PeriodKind.all => 'All time',
  };

  /// (from, to) or null for all time.
  (DateTime, DateTime)? range([DateTime? now]) {
    final n = now ?? DateTime.now();
    return switch (kind) {
      PeriodKind.thisMonth => (
        DateTime(n.year, n.month, 1),
        DateTime(n.year, n.month + 1, 0),
      ),
      PeriodKind.lastMonth => (
        DateTime(n.year, n.month - 1, 1),
        DateTime(n.year, n.month, 0),
      ),
      PeriodKind.thisYear => (DateTime(n.year, 1, 1), DateTime(n.year, 12, 31)),
      PeriodKind.custom => (customFrom!, customTo!),
      PeriodKind.all => null,
    };
  }

  String describe() {
    final r = range();
    return r == null
        ? 'All time'
        : '${dateFmt.format(r.$1)} – ${dateFmt.format(r.$2)}';
  }

  Map<String, dynamic> params() {
    final r = range();
    return r == null ? {'all': true} : {'from': ymd(r.$1), 'to': ymd(r.$2)};
  }
}

class QuoteLine {
  QuoteLine.fromJson(Map<String, dynamic> j)
    : programName = j['programName'],
      durationType = DurationType.fromApi(j['durationType']),
      startDate = toDate(j['startDate'])!,
      endDate = toDate(j['endDate'])!,
      amount = toD(j['amount']),
      couponCode = j['couponCode'],
      discount = toD(j['discount']),
      lineTotal = toD(j['lineTotal']);
  final String programName;
  final DurationType durationType;
  final DateTime startDate;
  final DateTime endDate;
  final double amount;
  final String? couponCode;
  final double discount;
  final double lineTotal;
}

class Quote {
  Quote.fromJson(Map<String, dynamic> j)
    : lines = (j['lines'] as List).map((e) => QuoteLine.fromJson(e)).toList(),
      subtotal = toD(j['subtotal']),
      invoiceCouponCode = j['invoiceCouponCode'],
      couponDiscount = toD(j['couponDiscount']),
      manualDiscount = toD(j['manualDiscount']),
      total = toD(j['total']);
  final List<QuoteLine> lines;
  final double subtotal;
  final String? invoiceCouponCode;
  final double couponDiscount;
  final double manualDiscount;
  final double total;
}

class Membership {
  Membership.fromJson(Map<String, dynamic> j)
    : programName = j['programName'],
      programColor = j['programColor'],
      durationType = DurationType.fromApi(j['durationType']),
      startDate = toDate(j['startDate'])!,
      endDate = toDate(j['endDate'])!,
      price = toD(j['price']),
      state = j['state'],
      trainerCode = j['trainerCode'],
      trainerName = j['trainerName'],
      invoiceNo = j['invoiceNo'],
      paid = j['paid'],
      daysLeft = j['daysLeft'];
  final String programName;
  final String programColor;
  final DurationType durationType;
  final DateTime startDate;
  final DateTime endDate;
  final double price;

  /// UPCOMING / ACTIVE / EXPIRED / CANCELLED
  final String state;
  final String? trainerCode;
  final String? trainerName;
  final String invoiceNo;
  final bool paid;
  final int daysLeft;

  Pastel get pastel => programPastel(programColor);
}

class MembershipSummary {
  MembershipSummary.fromJson(Map<String, dynamic> j)
    : current = (j['current'] as List)
          .map((e) => Membership.fromJson(e))
          .toList(),
      recentPast = (j['recentPast'] as List)
          .map((e) => Membership.fromJson(e))
          .toList(),
      total = j['total'];

  /// Current and upcoming.
  final List<Membership> current;

  /// Last few ended/cancelled.
  final List<Membership> recentPast;
  final int total;
}

class Coupon {
  Coupon.fromJson(Map<String, dynamic> j)
    : code = j['code'],
      description = j['description'],
      invoiceScope = j['scope'] == 'INVOICE',
      programId = j['programId'],
      programName = j['programName'],
      percent = j['discountType'] == 'PERCENT',
      discountValue = toD(j['discountValue']),
      maxDiscount = j['maxDiscount'] == null ? null : toD(j['maxDiscount']),
      minAmount = j['minAmount'] == null ? null : toD(j['minAmount']),
      validFrom = toDate(j['validFrom'])!,
      validTo = toDate(j['validTo']),
      usageLimit = j['usageLimit'],
      usedCount = j['usedCount'],
      active = j['active'];
  final String code;
  final String? description;
  final bool invoiceScope;
  final String? programId;
  final String? programName;
  final bool percent;
  final double discountValue;
  final double? maxDiscount;
  final double? minAmount;
  final DateTime validFrom;
  final DateTime? validTo;
  final int? usageLimit;
  final int usedCount;
  final bool active;

  String get discountLabel => percent
      ? '${discountValue == discountValue.roundToDouble() ? discountValue.toInt() : discountValue}% off'
            '${maxDiscount == null ? '' : ' (up to ${formatPrice(maxDiscount!)})'}'
      : '${formatPrice(discountValue)} off';

  String get appliesTo =>
      invoiceScope ? 'Whole invoice' : (programName ?? 'Any program');
}
