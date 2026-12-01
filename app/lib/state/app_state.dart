// State aplikasi dengan Provider dan ChangeNotifier
// AuthState untuk sesi login, CartState untuk keranjang, WishlistState untuk favorit

import 'package:flutter/foundation.dart';

import '../data/app_preferences.dart';
import '../data/shop_repository.dart';

class User {
  User(this.json);
  final Json json;
  // ID pengguna
  String get id => json['id'] as String;
  // Nama pengguna
  String get name => json['name'] as String? ?? '';
  // Email pengguna
  String get email => json['email'] as String? ?? '';
  // Nomor HP pengguna
  String get phone => json['phone'] as String? ?? '';
  // Alamat pengguna
  String get address => json['address'] as String? ?? '';
  // Tanggal lahir pengguna
  String? get birthDate => json['birthDate'] as String?;
  // Peran pengguna
  String get role => json['role'] as String? ?? 'buyer';
  // Mengecek apakah pengguna penjual
  bool get isSeller => role == 'seller';
  // Mengecek apakah pengguna admin
  bool get isAdmin => json['isAdmin'] == true;
  // Mengecek apakah pengguna diblokir
  bool get banned => json['banned'] == true;
  // Inisial nama untuk avatar
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts[1][0] : '')).toUpperCase();
  }
}

enum AuthStatus { loading, onboarding, signedOut, needsRole, signedIn }

// Sesi login, data pengguna aktif, dan peran
class AuthState extends ChangeNotifier {
  AuthState(this.repo, this.prefs);

  final ShopRepository repo;
  final AppPreferences prefs;
  User? user;
  AuthStatus status = AuthStatus.loading;

  // Memulihkan sesi dari penyimpanan saat aplikasi dibuka
  Future<void> bootstrap() async {
    if (!await prefs.isOnboarded()) {
      status = AuthStatus.onboarding;
    } else {
      final id = await prefs.getSessionUserId();
      final json = id == null ? null : await repo.userById(id);
      if (json == null || json['banned'] == true) {
        // Akun yang diblokir admin dikeluarkan dari sesi
        if (json != null) await prefs.clearSession();
        status = AuthStatus.signedOut;
      } else {
        _setUser(json);
        status = user!.isAdmin || await prefs.isRoleChosen() ? AuthStatus.signedIn : AuthStatus.needsRole;
      }
    }
    notifyListeners();
  }

  // Menyimpan pengguna aktif
  void _setUser(Json json) {
    user = User(json);
    repo.currentUserId = user!.id;
  }

  // Menandai onboarding selesai
  Future<void> finishOnboarding() async {
    await prefs.setOnboarded();
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  // Login lalu memulai sesi
  Future<void> login(String email, String password) async => _startSession(await repo.login(email, password));

  // Daftar akun lalu memulai sesi
  Future<void> register(String name, String email, String password) async =>
      _startSession(await repo.register(name, email, password));

  // Memulai sesi setelah login atau daftar
  Future<void> _startSession(Json json) async {
    _setUser(json);
    await prefs.setSessionUserId(user!.id);
    // Admin tidak perlu memilih peran pembeli/penjual
    await prefs.setRoleChosen(user!.isAdmin);
    status = user!.isAdmin ? AuthStatus.signedIn : AuthStatus.needsRole;
    notifyListeners();
  }

  // Menyimpan peran yang dipilih
  Future<void> chooseRole(String role) async {
    _setUser(await repo.setRole(role));
    await prefs.setRoleChosen(true);
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  // Kembali ke layar pilih peran
  void switchRole() {
    status = AuthStatus.needsRole;
    notifyListeners();
  }

  // Mengubah profil pengguna
  Future<void> updateProfile({String? name, String? phone, String? address, String? birthDate}) async {
    _setUser(await repo.updateProfile(name: name, phone: phone, address: address, birthDate: birthDate));
    notifyListeners();
  }

  // Mengganti password
  Future<void> changePassword(String oldPw, String newPw) => repo.changePassword(oldPw, newPw);

  // Keluar dari akun
  Future<void> logout() async {
    await prefs.clearSession();
    // Objek user tidak dikosongkan karena layar lama masih tampil selama animasi transisi
    repo.currentUserId = null;
    status = AuthStatus.signedOut;
    notifyListeners();
  }
}

// Keranjang belanja pengguna aktif dari SQLite
class CartState extends ChangeNotifier {
  CartState(this.repo);
  final ShopRepository repo;

  List<Json> items = [];
  int subtotal = 0;
  int selectedCount = 0;
  bool loading = false;

  // Jumlah seluruh barang di keranjang
  int get totalQty => items.fold(0, (s, i) => s + (i['qty'] as int));
  // Mengecek apakah semua item terpilih
  bool get allSelected => items.isNotEmpty && items.every((i) => i['selected'] == true);

  // Menerapkan data keranjang terbaru
  void _apply(Json j) {
    items = (j['items'] as List).cast<Json>();
    subtotal = j['subtotal'] as int;
    selectedCount = j['selectedCount'] as int;
    notifyListeners();
  }

  // Memuat keranjang dari database
  Future<void> load() async {
    loading = true;
    notifyListeners();
    try {
      _apply(await repo.cart());
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  // Menambah produk ke keranjang
  Future<void> add(String productId, {int qty = 1, String? size, String? color}) async =>
      _apply(await repo.addToCart(productId, qty: qty, size: size, color: color));

  // Mengubah jumlah item
  Future<void> setQty(String itemId, int qty) async => _apply(await repo.updateCartItem(itemId, qty: qty));

  // Memilih atau membatalkan pilihan item
  Future<void> toggle(String itemId, bool selected) async =>
      _apply(await repo.updateCartItem(itemId, selected: selected));

  // Memilih atau membatalkan pilihan semua item
  Future<void> selectAll(bool selected) async => _apply(await repo.selectAll(selected));

  // Menghapus item dari keranjang
  Future<void> remove(String itemId) async => _apply(await repo.removeCartItem(itemId));

  // Mengosongkan keranjang di memori
  void reset() {
    items = [];
    subtotal = 0;
    selectedCount = 0;
    notifyListeners();
  }
}

// Daftar favorit pengguna aktif dari Hive
class WishlistState extends ChangeNotifier {
  WishlistState(this.repo);
  final ShopRepository repo;
  Set<String> ids = {};

  // Memuat wishlist dari Hive
  Future<void> load() async {
    ids = repo.wishlistIds();
    notifyListeners();
  }

  // Mengecek apakah produk ada di wishlist
  bool contains(String id) => ids.contains(id);

  // Menambah atau menghapus produk dari wishlist
  Future<bool> toggle(String id) async {
    final added = await repo.toggleWishlist(id);
    ids = repo.wishlistIds();
    notifyListeners();
    return added;
  }

  // Mengosongkan wishlist di memori
  void reset() {
    ids = {};
    notifyListeners();
  }
}
