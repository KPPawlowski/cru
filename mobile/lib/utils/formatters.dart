/// Pomocnicze funkcje formatowania kwot PLN, dat oraz liczb w języku polskim.
library;

String formatPln(double? value, {String fallback = 'Brak kwoty'}) {
  if (value == null || !value.isFinite) return fallback;
  final negative = value < 0;
  final absVal = value.abs();
  final fixed = absVal.toStringAsFixed(2);
  final parts = fixed.split('.');
  final intPart = _groupThousands(parts[0]);
  final decPart = parts[1];
  final sign = negative ? '-' : '';
  if (decPart == '00') {
    return '$sign$intPart zł';
  }
  return '$sign$intPart,$decPart zł';
}

String formatCount(int? value) {
  if (value == null) return '—';
  final negative = value < 0;
  final grouped = _groupThousands(value.abs().toString());
  return negative ? '-$grouped' : grouped;
}

String _groupThousands(String digits) {
  if (digits.length <= 3) return digits;
  final buf = StringBuffer();
  final firstGroupLen = digits.length % 3;
  var idx = 0;
  if (firstGroupLen > 0) {
    buf.write(digits.substring(0, firstGroupLen));
    idx = firstGroupLen;
    if (idx < digits.length) buf.write('\u00A0');
  }
  while (idx < digits.length) {
    buf.write(digits.substring(idx, idx + 3));
    idx += 3;
    if (idx < digits.length) buf.write('\u00A0');
  }
  return buf.toString();
}

String formatDatePl(DateTime? date, {String fallback = '—'}) {
  if (date == null) return fallback;
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  final y = date.year.toString().padLeft(4, '0');
  return '$d.$m.$y';
}

String formatDateIso(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String formatDateTimePl(DateTime date) {
  final datePart = formatDatePl(date);
  final hh = date.hour.toString().padLeft(2, '0');
  final mm = date.minute.toString().padLeft(2, '0');
  return '$datePart, $hh:$mm';
}
