// Penyimpanan wishlist dengan Hive (package hive_ce) sesuai materi Pertemuan 10
// Key berisi userId:productId agar wishlist tiap akun terpisah, value berisi productId
// Rujukan: https://pub.dev/packages/hive_ce

import 'package:hive_ce/hive_ce.dart';

class WishlistBox {
  WishlistBox._(this._box);

  final Box<String> _box;

  static const boxName = 'favorites';

  // Membuka box favorites sebelum digunakan
  static Future<WishlistBox> open() async => WishlistBox._(await Hive.openBox<String>(boxName));

  // Membuat kunci wishlist dari pengguna dan produk
  String _key(String userId, String productId) => '$userId:$productId';

  // Mengambil semua ID produk favorit milik pengguna
  Set<String> idsFor(String userId) =>
      _box.keys.cast<String>().where((k) => k.startsWith('$userId:')).map((k) => _box.get(k)!).toSet();

  // Mengecek apakah produk ada di wishlist
  bool contains(String userId, String productId) => _box.containsKey(_key(userId, productId));

  // Menambah ke favorit bila belum ada, menghapus bila sudah ada
  Future<bool> toggle(String userId, String productId) async {
    final key = _key(userId, productId);
    if (_box.containsKey(key)) {
      await _box.delete(key);
      return false;
    }
    await _box.put(key, productId);
    return true;
  }

  // Menghapus produk dari semua wishlist saat produk dihapus penjual
  Future<void> removeProduct(String productId) async {
    final keys = _box.keys.cast<String>().where((k) => k.endsWith(':$productId')).toList();
    await _box.deleteAll(keys);
  }
}
