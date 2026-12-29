/// All money is integer paise, matching the backend.
String rupees(int paise) {
  final value = paise / 100;
  return '₹${value.toStringAsFixed(paise % 100 == 0 ? 0 : 2)}';
}
