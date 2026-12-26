import 'package:intl/intl.dart';

final _inr0 = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);
final _inr2 = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

/// ₹1,200 or ₹1,234.50
String formatPrice(double v) =>
    v == v.roundToDouble() ? _inr0.format(v) : _inr2.format(v);

final dateFmt = DateFormat('dd MMM yyyy');

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

double toD(Object? v) => v == null ? 0 : (v as num).toDouble();
DateTime? toDate(Object? v) => v == null ? null : DateTime.parse(v as String);
