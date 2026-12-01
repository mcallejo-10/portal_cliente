import 'package:intl/intl.dart';

/// "2026-11-15T10:00..." → "15 nov 2026"
String formatDate(String isoDate) {
  final date = DateTime.tryParse(isoDate);
  if (date == null) return '—';
  return DateFormat('d MMM y', 'es').format(date.toLocal());
}

/// 1452.0 → "1.452,00 €"
String formatMoney(double amount) {
  final format = NumberFormat.currency(locale: 'es', symbol: '€');
  return format.format(amount);
}

String formatName(String name) {
  if (name.isEmpty) return '—';
  name = name
      .toLowerCase()
      .split(' ')
      .map((word) {
        if (word.isEmpty) return '';
        return word[0].toUpperCase() + word.substring(1);
      })
      .join(' ');
  return name;
}
