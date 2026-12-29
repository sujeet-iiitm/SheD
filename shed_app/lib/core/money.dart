/// All money is integer paise, matching the backend.
String rupees(int paise) {
  final value = paise / 100;
  return '₹${value.toStringAsFixed(paise % 100 == 0 ? 0 : 2)}';
}

/// Parses a rupee string (e.g. "120", "45.5", "45.50") into exact integer paise
/// without floating-point drift. Returns null if invalid or non-positive.
int? parseRupeesToPaise(String raw) {
  final trimmed = raw.trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(trimmed)) return null;
  final parts = trimmed.split('.');
  final whole = int.tryParse(parts[0]);
  if (whole == null) return null;
  final frac = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
  final total = whole * 100 + frac;
  return total > 0 ? total : null;
}
