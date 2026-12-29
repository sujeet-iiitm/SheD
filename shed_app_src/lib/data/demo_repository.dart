import 'models.dart';
import 'repository.dart';

/// Made-up shops for building the UI. The quote maths stands in for the server:
/// in the real app the phone never calculates a price.
class DemoRepository implements ShedRepository {
  static const _vendors = [
    Vendor(id: 'f1', type: VendorType.food, name: 'Demo Dhaba', isOpen: true, prepTimeMins: 20, distanceKm: 1.4),
    Vendor(id: 'f2', type: VendorType.food, name: 'Demo Sweets', isOpen: true, prepTimeMins: 10, distanceKm: 3.2),
    Vendor(id: 'g1', type: VendorType.grocery, name: 'Demo Kirana', isOpen: true, prepTimeMins: 15, distanceKm: 2.6),
    Vendor(id: 'g2', type: VendorType.grocery, name: 'Demo Mart', isOpen: false, prepTimeMins: 15, distanceKm: 4.8),
  ];

  static const _products = [
    Product(id: 'p1', vendorId: 'f1', name: 'Paneer Butter Masala', description: 'Creamy tomato gravy', isVeg: true,
        variants: [Variant('v1', 'Half', 9000), Variant('v2', 'Full', 16000)]),
    Product(id: 'p2', vendorId: 'f1', name: 'Chicken Curry', description: 'Home-style curry', isVeg: false,
        variants: [Variant('v3', 'Half', 12000), Variant('v4', 'Full', 22000)]),
    Product(id: 'p3', vendorId: 'f1', name: 'Tandoori Roti', description: 'From the clay oven', isVeg: true,
        variants: [Variant('v5', '1 pc', 1000)]),
    Product(id: 'p4', vendorId: 'f2', name: 'Rasgulla', description: 'Soft and syrupy', isVeg: true,
        variants: [Variant('v6', '4 pcs', 6000)]),
    Product(id: 'p5', vendorId: 'g1', name: 'Rice', description: 'Daily use rice',
        variants: [Variant('v7', '1kg', 6000), Variant('v8', '5kg', 28000)]),
    Product(id: 'p6', vendorId: 'g1', name: 'Mustard Oil', description: 'Kachi ghani',
        variants: [Variant('v9', '500ml', 9500), Variant('v10', '1L', 18000, inStock: false)]),
    Product(id: 'p7', vendorId: 'g2', name: 'Sugar', description: 'White sugar',
        variants: [Variant('v11', '1kg', 4800)]),
  ];

  @override
  Future<List<Vendor>> vendors(VendorType type, String query) async {
    final q = query.trim().toLowerCase();
    return _vendors.where((v) {
      if (v.type != type) return false;
      if (q.isEmpty) return true;
      return v.name.toLowerCase().contains(q) ||
          _products.any((p) => p.vendorId == v.id && p.name.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Future<Vendor> vendor(String id) async => _vendors.firstWhere((v) => v.id == id);

  @override
  Future<List<Product>> products(String vendorId) async =>
      _products.where((p) => p.vendorId == vendorId).toList();

  @override
  Future<Quote> quote(String vendorId, Map<String, int> qtyByVariant, PaymentMethod method) async {
    final shop = await vendor(vendorId);
    final km = shop.distanceKm;
    if (km > 6) throw StateError('Outside delivery zone');

    final prices = {
      for (final p in _products)
        for (final v in p.variants) v.id: v.pricePaise,
    };
    final items = qtyByVariant.entries.fold(0, (sum, e) => sum + prices[e.key]! * e.value);
    final delivery = km <= 2 ? 1500 : (km <= 4 ? 2500 : 3500);
    final cod = method == PaymentMethod.cod
        ? (km <= 2 ? 500 : (5 + 1.25 * (km - 2)).round() * 100)
        : 0;
    final raw = shop.prepTimeMins + km * 4 + 5;
    return Quote(
      itemTotalPaise: items,
      deliveryFeePaise: delivery,
      codFeePaise: cod,
      etaMin: (raw / 5).ceil() * 5,
      etaMax: ((raw + 10) / 5).ceil() * 5,
    );
  }
}
