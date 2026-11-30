import 'package:flutter_test/flutter_test.dart';
import 'package:freshmarket_mobile/features/catalog/data/models/produk_model.dart';
import 'package:freshmarket_mobile/features/wishlist/data/repositories/wishlist_repository.dart';
import 'package:freshmarket_mobile/features/wishlist/data/wishlist_service.dart';

class _FakeWishlistRepository extends WishlistRepository {
  Set<int> remoteIds;
  bool shouldFailWrite = false;
  int addCalls = 0;
  int removeCalls = 0;

  _FakeWishlistRepository({Set<int>? initialIds})
      : remoteIds = {...?initialIds};

  @override
  String? get currentUserId => 'user-1';

  @override
  Future<Set<int>> fetchFavoriteProductIds() async => {...remoteIds};

  @override
  Future<void> addFavorite(int idProduk) async {
    addCalls++;
    if (shouldFailWrite) {
      throw Exception('Network error');
    }
    remoteIds.add(idProduk);
  }

  @override
  Future<void> removeFavorite(int idProduk) async {
    removeCalls++;
    if (shouldFailWrite) {
      throw Exception('Network error');
    }
    remoteIds.remove(idProduk);
  }
}

void main() {
  const sampleProduk = ProdukModel(
    idProduk: 101,
    nama: 'Mangga Harum Manis',
    kategori: 'Buah Lokal',
    harga: 28000,
    stok: 10,
    status: 'tersedia',
    jumlahFavorit: 5,
  );

  group('WishlistService', () {
    test('loads favorites, updates optimistic count delta, and clears', () async {
      final repo = _FakeWishlistRepository(initialIds: {202});
      final service = WishlistService.forTest(repository: repo);

      await service.loadFavorites();
      expect(service.isLoaded, isTrue);
      expect(service.count, 1);
      expect(service.isFavorite(202), isTrue);
      expect(service.isFavorite(101), isFalse);
      expect(service.displayFavoriteCount(sampleProduk), 5);

      final added = await service.toggleFavorite(101);
      expect(added, isTrue);
      expect(service.isFavorite(101), isTrue);
      expect(service.count, 2);
      expect(service.displayFavoriteCount(sampleProduk), 6);
      expect(repo.addCalls, 1);

      final removed = await service.toggleFavorite(101);
      expect(removed, isFalse);
      expect(service.isFavorite(101), isFalse);
      expect(service.count, 1);
      expect(service.displayFavoriteCount(sampleProduk), 5);
      expect(repo.removeCalls, 1);

      service.clear();
      expect(service.isLoaded, isFalse);
      expect(service.count, 0);
    });

    test('reverts optimistic toggle and count delta on remote failure', () async {
      final repo = _FakeWishlistRepository(initialIds: {101});
      final service = WishlistService.forTest(repository: repo);
      await service.loadFavorites();

      repo.shouldFailWrite = true;
      await expectLater(
        () => service.toggleFavorite(101),
        throwsException,
      );

      expect(service.isFavorite(101), isTrue);
      expect(service.count, 1);
      expect(service.displayFavoriteCount(sampleProduk), 5);
    });
  });
}
