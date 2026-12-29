import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'demo_repository.dart';
import 'models.dart';

/// Screens talk only to this. An API version replaces the demo one later.
abstract class ShedRepository {
  Future<List<Vendor>> vendors(VendorType type, String query);
  Future<Vendor> vendor(String id);
  Future<List<Product>> products(String vendorId);
  Future<Quote> quote(String vendorId, Map<String, int> qtyByVariant, PaymentMethod method);
}

final repositoryProvider = Provider<ShedRepository>((ref) => DemoRepository());
