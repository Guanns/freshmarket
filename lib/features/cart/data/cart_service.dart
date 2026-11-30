import 'package:flutter/foundation.dart';
import '../../catalog/data/models/produk_model.dart';
import '../../orders/data/repositories/pesanan_repository.dart';

class CartItem {
  final ProdukModel produk;
  final int quantity;

  const CartItem({
    required this.produk,
    required this.quantity,
  });

  int get subtotal => produk.harga * quantity;

  CartItem copyWith({
    ProdukModel? produk,
    int? quantity,
  }) {
    return CartItem(
      produk: produk ?? this.produk,
      quantity: quantity ?? this.quantity,
    );
  }
}

class CartService extends ChangeNotifier {
  CartService._();

  @visibleForTesting
  CartService.forTest();

  static final CartService instance = CartService._();

  final Map<int, CartItem> _items = {};

  List<CartItem> get items => List.unmodifiable(_items.values);

  bool get isEmpty => _items.isEmpty;

  int get totalQuantity =>
      _items.values.fold<int>(0, (sum, item) => sum + item.quantity);

  int get subtotal =>
      _items.values.fold<int>(0, (sum, item) => sum + item.subtotal);

  int quantityFor(int idProduk) => _items[idProduk]?.quantity ?? 0;

  void addItem(ProdukModel produk, {int quantity = 1}) {
    if (quantity <= 0 || !produk.isAvailable) return;

    final existing = _items[produk.idProduk];
    final nextQty = (existing?.quantity ?? 0) + quantity;
    final clampedQty = nextQty.clamp(1, produk.stok);

    _items[produk.idProduk] = CartItem(
      produk: produk,
      quantity: clampedQty,
    );
    notifyListeners();
  }

  void updateQuantity(int idProduk, int quantity) {
    final existing = _items[idProduk];
    if (existing == null) return;

    if (quantity <= 0) {
      _items.remove(idProduk);
    } else {
      final maxStock = existing.produk.stok > 0 ? existing.produk.stok : quantity;
      _items[idProduk] = existing.copyWith(
        quantity: quantity.clamp(1, maxStock),
      );
    }
    notifyListeners();
  }

  void removeItem(int idProduk) {
    if (_items.remove(idProduk) != null) {
      notifyListeners();
    }
  }

  void clear() {
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
  }

  List<OrderItemInput> toOrderItems() {
    return _items.values
        .map(
          (item) => OrderItemInput(
            idProduk: item.produk.idProduk,
            jumlah: item.quantity,
            harga: item.produk.harga,
          ),
        )
        .toList();
  }
}
