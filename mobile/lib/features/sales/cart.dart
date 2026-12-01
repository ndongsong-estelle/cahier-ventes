import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../products/product.dart';

class CartLine {
  const CartLine(this.product, this.quantity);
  final Product product;
  final int quantity;

  int get total => product.sellingPrice * quantity;
}

class Cart {
  const Cart({
    this.lines = const [],
    this.discountType = 'none',
    this.discountValue = 0,
  });

  final List<CartLine> lines;

  /// none | fixed | percent
  final String discountType;
  final int discountValue;

  bool get isEmpty => lines.isEmpty;
  int get gross => lines.fold(0, (s, l) => s + l.total);

  /// Même règle que le serveur : % arrondi à l'entier inférieur, jamais plus que le brut.
  int get discount => switch (discountType) {
    'percent' => gross * discountValue.clamp(0, 100) ~/ 100,
    'fixed' => discountValue.clamp(0, gross),
    _ => 0,
  };

  int get net => gross - discount;

  int quantityOf(String productId) =>
      lines.where((l) => l.product.id == productId).fold(0, (s, l) => s + l.quantity);

  Cart copyWith({List<CartLine>? lines, String? discountType, int? discountValue}) => Cart(
    lines: lines ?? this.lines,
    discountType: discountType ?? this.discountType,
    discountValue: discountValue ?? this.discountValue,
  );
}

/// Panier de la vente en cours : il reste intact quand on ferme une fenêtre ou qu'on change d'écran.
class CartController extends Notifier<Cart> {
  @override
  Cart build() => const Cart();

  /// false si le stock suivi ne permet pas une unité de plus.
  bool add(Product p) {
    if (p.trackStock && state.quantityOf(p.id) + 1 > (p.stockQuantity ?? 0)) {
      return false;
    }
    final i = state.lines.indexWhere((l) => l.product.id == p.id);
    final lines = [...state.lines];
    if (i < 0) {
      lines.add(CartLine(p, 1));
    } else {
      lines[i] = CartLine(lines[i].product, lines[i].quantity + 1);
    }
    state = state.copyWith(lines: lines);
    return true;
  }

  void decrement(String productId) {
    final lines = <CartLine>[];
    for (final l in state.lines) {
      if (l.product.id != productId) {
        lines.add(l);
      } else if (l.quantity > 1) {
        lines.add(CartLine(l.product, l.quantity - 1));
      }
    }
    state = state.copyWith(lines: lines);
  }

  void setDiscount(String type, int value) =>
      state = state.copyWith(discountType: type, discountValue: value);

  void clear() => state = const Cart();
}

final cartProvider = NotifierProvider<CartController, Cart>(CartController.new);
