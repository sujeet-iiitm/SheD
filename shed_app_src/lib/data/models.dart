enum Role { user, vendor, rider, admin }

enum VendorType { food, grocery }

enum PaymentMethod { upi, cod }

class Vendor {
  const Vendor({
    required this.id,
    required this.type,
    required this.name,
    required this.isOpen,
    required this.prepTimeMins,
    required this.distanceKm,
  });
  final String id;
  final VendorType type;
  final String name;
  final bool isOpen;
  final int prepTimeMins;
  final double distanceKm;
}

class Variant {
  const Variant(this.id, this.label, this.pricePaise, {this.inStock = true});
  final String id;
  final String label;
  final int pricePaise;
  final bool inStock;
}

class Product {
  const Product({
    required this.id,
    required this.vendorId,
    required this.name,
    required this.description,
    required this.variants,
    this.isVeg,
  });
  final String id;
  final String vendorId;
  final String name;
  final String description;
  final bool? isVeg; // null for groceries
  final List<Variant> variants;
}

class Quote {
  const Quote({
    required this.itemTotalPaise,
    required this.deliveryFeePaise,
    required this.codFeePaise,
    required this.etaMin,
    required this.etaMax,
  });
  final int itemTotalPaise;
  final int deliveryFeePaise;
  final int codFeePaise;
  final int etaMin;
  final int etaMax;
  int get totalPaise => itemTotalPaise + deliveryFeePaise + codFeePaise;
}
