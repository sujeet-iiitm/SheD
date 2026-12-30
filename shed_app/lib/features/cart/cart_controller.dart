import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../auth/session.dart';

class CartLine {
  const CartLine(this.product, this.variant, this.qty);

  final Product product;
  final Variant variant;
  final int qty;
}

class Cart {
  const Cart({this.vendorId, this.vendorName, this.lines = const {}});

  final String? vendorId;
  final String? vendorName;
  final Map<String, CartLine> lines; // key: variant id

  int get count => lines.values.fold(0, (n, l) => n + l.qty);
  int get itemTotalPaise => lines.values.fold(0, (n, l) => n + l.variant.pricePaise * l.qty);
  Map<String, int> get quantities => lines.map((id, l) => MapEntry(id, l.qty));
  int qtyOf(String variantId) => lines[variantId]?.qty ?? 0;

  /// True when adding from [other] would mix two shops.
  bool conflictsWith(String other) => vendorId != null && vendorId != other;
}

class CartController extends Notifier<Cart> {
  static const maxQty = 20;

  @override
  Cart build() {
    ref.watch(currentUserIdProvider);
    return const Cart();
  }

  /// Returns false, changing nothing, if the item is out of stock or from a different shop.
  bool add(Product product, Variant variant, {String? vendorName}) {
    if (!product.inStock || !variant.inStock || state.conflictsWith(product.vendorId)) {
      return false;
    }
    final qty = (state.lines[variant.id]?.qty ?? 0) + 1;
    if (qty > maxQty) return true;
    state = Cart(
      vendorId: product.vendorId,
      vendorName: vendorName ?? state.vendorName,
      lines: {...state.lines, variant.id: CartLine(product, variant, qty)},
    );
    return true;
  }

  void removeOne(String variantId) {
    final line = state.lines[variantId];
    if (line == null) return;
    final lines = {...state.lines};
    if (line.qty <= 1) {
      lines.remove(variantId);
    } else {
      lines[variantId] = CartLine(line.product, line.variant, line.qty - 1);
    }
    state = lines.isEmpty
        ? const Cart()
        : Cart(vendorId: state.vendorId, vendorName: state.vendorName, lines: lines);
  }

  void removeVariant(String variantId) {
    if (!state.lines.containsKey(variantId)) return;
    final lines = {...state.lines}..remove(variantId);
    state = lines.isEmpty
        ? const Cart()
        : Cart(vendorId: state.vendorId, vendorName: state.vendorName, lines: lines);
  }

  void clear() => state = const Cart();
}

final cartProvider = NotifierProvider<CartController, Cart>(CartController.new);
