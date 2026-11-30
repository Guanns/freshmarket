import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../catalog/data/models/produk_model.dart';
import 'repositories/wishlist_repository.dart';

class WishlistService extends ChangeNotifier {
  WishlistService._() : _repository = WishlistRepository();

  @visibleForTesting
  WishlistService.forTest({WishlistRepository? repository})
      : _repository = repository ?? WishlistRepository();

  static final WishlistService instance = WishlistService._();

  final WishlistRepository _repository;
  final Set<int> _favoriteIds = {};
  final Map<int, int> _countDeltas = {};

  bool _isLoaded = false;
  bool _isLoading = false;
  StreamSubscription<AuthState>? _authSubscription;

  Set<int> get favoriteIds => Set.unmodifiable(_favoriteIds);

  int get count => _favoriteIds.length;

  bool get isLoaded => _isLoaded;

  bool get isLoading => _isLoading;

  bool isFavorite(int idProduk) => _favoriteIds.contains(idProduk);

  int displayFavoriteCount(ProdukModel produk) {
    final adjusted = produk.jumlahFavorit + (_countDeltas[produk.idProduk] ?? 0);
    return adjusted < 0 ? 0 : adjusted;
  }

  void bindAuthState() {
    if (_authSubscription != null) return;
    _authSubscription =
        SupabaseService.client.auth.onAuthStateChange.listen((data) {
      if (data.session == null || data.event == AuthChangeEvent.signedOut) {
        clear();
      } else {
        loadFavorites();
      }
    });
  }

  Future<void> ensureLoaded() async {
    if (_isLoaded || _isLoading) return;
    if (_repository.currentUserId == null) return;
    await loadFavorites();
  }

  Future<void> loadFavorites() async {
    if (_isLoading) return;
    if (_repository.currentUserId == null) {
      clear();
      return;
    }

    _isLoading = true;
    try {
      final ids = await _repository.fetchFavoriteProductIds();
      _favoriteIds
        ..clear()
        ..addAll(ids);
      _countDeltas.clear();
      _isLoaded = true;
      notifyListeners();
    } catch (_) {
      // Keep existing state if background sync fails.
    } finally {
      _isLoading = false;
    }
  }

  void clearCountDeltas() {
    if (_countDeltas.isEmpty) return;
    _countDeltas.clear();
    notifyListeners();
  }

  void clear() {
    if (_favoriteIds.isEmpty && _countDeltas.isEmpty && !_isLoaded) return;
    _favoriteIds.clear();
    _countDeltas.clear();
    _isLoaded = false;
    notifyListeners();
  }

  /// Optimistically toggles [idProduk] in the user's wishlist.
  /// Returns `true` if now favorited, `false` if removed.
  /// Reverts local state and rethrows if the remote write fails.
  Future<bool> toggleFavorite(int idProduk) async {
    final wasFavorite = _favoriteIds.contains(idProduk);
    final nextFavorite = !wasFavorite;
    final prevDelta = _countDeltas[idProduk] ?? 0;

    if (nextFavorite) {
      _favoriteIds.add(idProduk);
    } else {
      _favoriteIds.remove(idProduk);
    }
    _countDeltas[idProduk] = prevDelta + (nextFavorite ? 1 : -1);
    notifyListeners();

    try {
      if (nextFavorite) {
        await _repository.addFavorite(idProduk);
      } else {
        await _repository.removeFavorite(idProduk);
      }
      return nextFavorite;
    } catch (e) {
      if (wasFavorite) {
        _favoriteIds.add(idProduk);
      } else {
        _favoriteIds.remove(idProduk);
      }
      if (prevDelta == 0) {
        _countDeltas.remove(idProduk);
      } else {
        _countDeltas[idProduk] = prevDelta;
      }
      notifyListeners();
      rethrow;
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
