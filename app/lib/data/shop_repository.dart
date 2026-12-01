// Back-end lokal ShopYu, semua operasi insert, query, update, dan delete dipusatkan di sini
// Query memakai parameter ? untuk mencegah SQL injection, dan checkout memakai transaksi

import 'package:sqflite/sqflite.dart';

import '../core/format.dart';
import 'catalog_api.dart';
import 'local_database.dart';
import 'seed_data.dart';
import 'wishlist_box.dart';

typedef Json = Map<String, dynamic>;

// Kesalahan yang pesannya aman ditampilkan ke pengguna
class AppException implements Exception {
  AppException(this.message);
  final String message;
  // Mengembalikan pesan error
  @override
  String toString() => message;
}

class ShopRepository {
  ShopRepository(this._local, this._wishlist, {CatalogApi? catalogApi}) : _catalogApi = catalogApi ?? CatalogApi();

  final LocalDatabase _local;
  final WishlistBox _wishlist;
  final CatalogApi _catalogApi;

  // Database SQLite yang dipakai
  Database get _db => _local.db;

  // ID pengguna yang sedang login, diisi oleh AuthState
  String? currentUserId;

  // ID pengguna aktif, error bila belum login
  String get _uid {
    final id = currentUserId;
    if (id == null) throw AppException('Silakan login terlebih dahulu');
    return id;
  }

  // Data Statis

  static const categories = <Json>[
    {'id': 'Pakaian', 'name': 'Pakaian'},
    {'id': 'Sepatu', 'name': 'Sepatu'},
    {'id': 'Tas', 'name': 'Tas'},
    {'id': 'Elektronik', 'name': 'Elektronik'},
  ];

  static const shippingMethods = <Json>[
    {'id': 'regular', 'label': 'Reguler (2-4 hari)', 'fee': 15000},
    {'id': 'express', 'label': 'Express (1-2 hari)', 'fee': 30000},
    {'id': 'sameday', 'label': 'Same Day', 'fee': 45000},
  ];

  static const paymentMethods = <Json>[
    {'id': 'bank', 'label': 'Transfer Bank', 'detail': 'BCA, BRI, BNI, Mandiri'},
    {'id': 'ewallet', 'label': 'E-Wallet', 'detail': 'OVO, GoPay, DANA, ShopeePay'},
    {'id': 'card', 'label': 'Kartu Kredit / Debit', 'detail': 'Visa, Mastercard'},
    {'id': 'cod', 'label': 'Bayar di Tempat (COD)', 'detail': 'Bayar saat barang tiba'},
  ];

  // Perubahan status yang boleh dilakukan penjual
  static const sellerTransitions = {
    'new': ['processing', 'cancelled'],
    'processing': ['shipped'],
    'shipped': ['completed'],
  };

  // Fungsi Bantuan

  // Membuat ID berprefiks berurutan dari tabel counters
  Future<String> _nextId(DatabaseExecutor tx, String prefix) async {
    final rows = await tx.query('counters', where: 'prefix = ?', whereArgs: [prefix]);
    final next = (rows.isEmpty ? 100 : rows.first['value'] as int) + 1;
    await tx.insert('counters', {'prefix': prefix, 'value': next}, conflictAlgorithm: ConflictAlgorithm.replace);
    return '$prefix$next';
  }

  // Membuat salt acak untuk password
  String _salt() => DateTime.now().microsecondsSinceEpoch.toRadixString(36).padLeft(16, '0');

  // Memecah teks berkoma menjadi daftar
  List<String> _split(Object? csv) =>
      (csv as String? ?? '').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  // Menyimpan daftar atau teks berkoma sebagai teks berkoma tanpa spasi
  String _joinList(Object? v) {
    final list = v is List ? v.map((e) => '$e') : '${v ?? ''}'.split(',');
    return list.map((e) => e.trim()).where((e) => e.isNotEmpty).join(',');
  }

  // Waktu sekarang dalam format ISO UTC
  static String _now() => DateTime.now().toUtc().toIso8601String();

  // Mengubah baris users menjadi data pengguna
  Json _userOut(Map<String, Object?> u, {String? storeId}) => {
    'id': u['id'],
    'name': u['name'],
    'email': u['email'],
    'phone': u['phone'] ?? '',
    'address': u['address'] ?? '',
    'birthDate': u['birth_date'],
    'role': u['role'],
    'storeId': storeId,
    'isAdmin': u['is_admin'] == 1,
    'banned': u['banned'] == 1,
  };

  // Mengubah baris stores menjadi data toko
  Json _storeOut(Map<String, Object?> s) => {
    'id': s['id'],
    'ownerId': s['owner_id'],
    'name': s['name'],
    'description': s['description'],
    'logoUrl': s['logo_url'],
    'active': s['active'] == 1,
    'acceptNewOrders': s['accept_new_orders'] == 1,
    'rating': s['rating'],
    'ratingCount': s['rating_count'],
  };

  // Mengubah baris products menjadi data produk
  Json _productOut(Map<String, Object?> p) => {
    'id': p['id'],
    'storeId': p['store_id'],
    'storeName': p['store_name'] ?? '-',
    'name': p['name'],
    'description': p['description'],
    'category': p['category'],
    'price': p['price'],
    'stock': p['stock'],
    'rating': p['rating'],
    'reviewCount': p['review_count'],
    'sold': p['sold'],
    'colors': _split(p['colors']),
    'sizes': _split(p['sizes']),
    'imageUrl': p['image_url'],
    'active': p['active'] == 1,
    'fromInternet': p['remote_id'] != null,
  };

  // Query produk beserta nama tokonya
  static const _productSelect = '''
    SELECT p.*, s.name AS store_name
    FROM products p JOIN stores s ON s.id = p.store_id''';

  // Autentikasi dan Profil

  // Mengambil data pengguna berdasarkan ID
  Future<Json?> userById(String id) async {
    final rows = await _db.query('users', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return _userOut(rows.first, storeId: await _storeIdOf(id));
  }

  // Mengambil ID toko milik pengguna
  Future<String?> _storeIdOf(String userId) async {
    final rows = await _db.query('stores', columns: ['id'], where: 'owner_id = ?', whereArgs: [userId]);
    return rows.isEmpty ? null : rows.first['id'] as String;
  }

  // Mendaftarkan akun baru
  Future<Json> register(String name, String email, String password, {String role = 'buyer'}) async {
    name = name.trim();
    email = email.trim().toLowerCase();
    if (name.length < 2) throw AppException('Nama terlalu pendek');
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      throw AppException('Format email tidak valid');
    }
    if (password.length < 6) throw AppException('Password minimal 6 karakter');
    final exists = await _db.query('users', where: 'email = ?', whereArgs: [email]);
    if (exists.isNotEmpty) throw AppException('Email sudah terdaftar');

    final id = await _db.transaction((tx) async {
      final id = await _nextId(tx, 'U');
      final salt = _salt();
      await tx.insert('users', {
        'id': id,
        'name': name,
        'email': email,
        'role': role == 'seller' ? 'seller' : 'buyer',
        'salt': salt,
        'password_hash': hashPassword(password, salt),
      });
      if (role == 'seller') await _ensureStore(tx, id, name);
      return id;
    });
    return (await userById(id))!;
  }

  // Login dengan email dan password
  Future<Json> login(String email, String password) async {
    final rows = await _db.query('users', where: 'email = ?', whereArgs: [email.trim().toLowerCase()]);
    if (rows.isEmpty || hashPassword(password, rows.first['salt'] as String) != rows.first['password_hash']) {
      throw AppException('Email atau password salah');
    }
    if (rows.first['banned'] == 1) throw AppException('Akun Anda diblokir oleh admin');
    return (await userById(rows.first['id'] as String))!;
  }

  // Mengubah data profil pengguna
  Future<Json> updateProfile({String? name, String? phone, String? address, String? birthDate}) async {
    final values = <String, Object?>{
      if (name != null) 'name': name.trim(),
      if (phone != null) 'phone': phone.trim(),
      if (address != null) 'address': address.trim(),
      if (birthDate != null) 'birth_date': birthDate.isEmpty ? null : birthDate,
    };
    if (name != null && name.trim().length < 2) throw AppException('Nama terlalu pendek');
    await _db.update('users', values, where: 'id = ?', whereArgs: [_uid]);
    return (await userById(_uid))!;
  }

  // Mengganti peran, toko dibuat otomatis saat menjadi penjual
  Future<Json> setRole(String role) async {
    if (role != 'buyer' && role != 'seller') throw AppException('Peran tidak valid');
    await _db.transaction((tx) async {
      await tx.update('users', {'role': role}, where: 'id = ?', whereArgs: [_uid]);
      if (role == 'seller') {
        final u = await tx.query('users', columns: ['name'], where: 'id = ?', whereArgs: [_uid]);
        await _ensureStore(tx, _uid, u.first['name'] as String);
      }
    });
    return (await userById(_uid))!;
  }

  // Mengganti password pengguna
  Future<void> changePassword(String oldPw, String newPw) async {
    final rows = await _db.query('users', where: 'id = ?', whereArgs: [_uid]);
    if (hashPassword(oldPw, rows.first['salt'] as String) != rows.first['password_hash']) {
      throw AppException('Password lama salah');
    }
    if (newPw.length < 6) throw AppException('Password baru minimal 6 karakter');
    final salt = _salt();
    await _db.update(
      'users',
      {'salt': salt, 'password_hash': hashPassword(newPw, salt)},
      where: 'id = ?',
      whereArgs: [_uid],
    );
  }

  // Membuat toko bila pengguna belum punya toko
  Future<void> _ensureStore(DatabaseExecutor tx, String userId, String ownerName) async {
    final existing = await tx.query('stores', where: 'owner_id = ?', whereArgs: [userId]);
    if (existing.isNotEmpty) return;
    await tx.insert('stores', {'id': await _nextId(tx, 'S'), 'owner_id': userId, 'name': '$ownerName Store'});
  }

  // Katalog

  // Mengambil produk aktif dengan pencarian nama dan filter kategori
  Future<List<Json>> products({String q = '', String? category}) async {
    final where = ['p.active = 1', 's.active = 1', 's.owner_id NOT IN (SELECT id FROM users WHERE banned = 1)'];
    final args = <Object?>[];
    if (category != null && category.isNotEmpty) {
      where.add('p.category = ?');
      args.add(category);
    }
    if (q.trim().isNotEmpty) {
      where.add('(p.name LIKE ? OR p.category LIKE ?)');
      args.addAll(['%${q.trim()}%', '%${q.trim()}%']);
    }
    final rows = await _db.rawQuery('$_productSelect WHERE ${where.join(' AND ')} ORDER BY p.sold DESC', args);
    return rows.map(_productOut).toList();
  }

  // Mengambil detail satu produk
  Future<Json> product(String id) async {
    final rows = await _db.rawQuery('$_productSelect WHERE p.id = ?', [id]);
    if (rows.isEmpty) throw AppException('Produk tidak ditemukan');
    return _productOut(rows.first);
  }

  // Mengunduh katalog dari internet lalu menyimpannya ke SQLite
  Future<int> importRemoteCatalog() async {
    final remote = await _catalogApi.fetchProducts();
    var added = 0;
    await _db.transaction((tx) async {
      final store = await tx.query('stores', columns: ['id'], orderBy: 'id', limit: 1);
      if (store.isEmpty) return;
      for (final r in remote) {
        final existing = await tx.query('products', columns: ['id'], where: 'remote_id = ?', whereArgs: [r.remoteId]);
        if (existing.isNotEmpty) {
          // Perbarui info katalog tanpa menimpa stok dan harga yang diubah penjual
          await tx.update(
            'products',
            {'name': r.name, 'description': r.description, 'image_url': r.imageUrl},
            where: 'remote_id = ?',
            whereArgs: [r.remoteId],
          );
          continue;
        }
        await tx.insert('products', {
          'id': await _nextId(tx, 'P'),
          'store_id': store.first['id'],
          'remote_id': r.remoteId,
          'name': r.name,
          'description': r.description,
          'category': r.category,
          'price': r.price,
          'stock': r.stock,
          'rating': r.rating,
          'review_count': r.reviewCount,
          'sizes': r.sizes,
          'image_url': r.imageUrl,
          'created_at': _now(),
        });
        added++;
      }
    });
    return added;
  }

  // Mengambil daftar voucher
  Future<List<Json>> vouchers({bool includeInactive = false}) async {
    final rows = await _db.query(
      'vouchers',
      where: includeInactive ? null : 'active = 1',
      orderBy: includeInactive ? 'code' : 'min_spend DESC',
    );
    return rows
        .map(
          (v) => {
            'code': v['code'],
            'type': v['type'],
            'value': v['value'],
            'maxDiscount': v['max_discount'],
            'minSpend': v['min_spend'],
            'label': v['label'],
            'active': v['active'] == 1,
          },
        )
        .toList();
  }

  // Validasi kode voucher dan menghitung potongannya
  Future<Json> validateVoucher(String code, int subtotal, int shippingFee) async {
    final rows = await _db.query('vouchers', where: 'code = ? AND active = 1', whereArgs: [code.trim().toUpperCase()]);
    if (rows.isEmpty) throw AppException('Voucher tidak ditemukan');
    final v = rows.first;
    return {
      'code': v['code'],
      'type': v['type'],
      'maxDiscount': v['max_discount'],
      'label': v['label'],
      'discount': _discountFor(v, subtotal, shippingFee),
    };
  }

  // Menghitung potongan dari sebuah voucher
  int _discountFor(Map<String, Object?> v, int subtotal, int shippingFee) {
    final minSpend = v['min_spend'] as int;
    if (subtotal < minSpend) throw AppException('Minimal belanja Rp$minSpend untuk voucher ini');
    final value = v['value'] as int;
    final d = switch (v['type']) {
      'percent' => subtotal * value ~/ 100,
      'shipping' => shippingFee,
      _ => value,
    };
    return d.clamp(0, v['max_discount'] as int).clamp(0, subtotal + shippingFee);
  }

  // Keranjang

  // Mengambil isi keranjang beserta ringkasannya
  Future<Json> cart() async {
    final rows = await _db.rawQuery(
      '''
      SELECT c.id AS cart_id, c.qty, c.size, c.color, c.selected, p.*, s.name AS store_name
      FROM cart_items c
      JOIN products p ON p.id = c.product_id
      JOIN stores s ON s.id = p.store_id
      WHERE c.user_id = ?
      ORDER BY c.rowid''',
      [_uid],
    );
    final items = [
      for (final r in rows)
        {
          'id': r['cart_id'],
          'productId': r['id'],
          'qty': r['qty'],
          'size': r['size'],
          'color': r['color'],
          'selected': r['selected'] == 1,
          'product': _productOut(r),
        },
    ];
    final selected = items.where((i) => i['selected'] == true);
    return {
      'items': items,
      'selectedCount': selected.fold<int>(0, (s, i) => s + (i['qty'] as int)),
      'subtotal': selected.fold<int>(0, (s, i) => s + ((i['product'] as Json)['price'] as int) * (i['qty'] as int)),
    };
  }

  // Menambah produk ke keranjang
  Future<Json> addToCart(String productId, {int qty = 1, String? size, String? color}) async {
    if (qty < 1) throw AppException('Jumlah minimal 1');
    final p = await product(productId);
    if (p['active'] != true) throw AppException('Produk tidak tersedia');
    final existing = await _db.query(
      'cart_items',
      // sqflite tidak menerima null sebagai argumen, jadi nilai kosong ditulis sebagai IS NULL
      where:
          'user_id = ? AND product_id = ? AND ${size == null ? 'size IS NULL' : 'size = ?'}'
          ' AND ${color == null ? 'color IS NULL' : 'color = ?'}',
      whereArgs: [_uid, productId, ?size, ?color],
    );
    final newQty = (existing.isEmpty ? 0 : existing.first['qty'] as int) + qty;
    if (newQty > (p['stock'] as int)) throw AppException('Stok tidak mencukupi');
    if (existing.isNotEmpty) {
      await _db.update(
        'cart_items',
        {'qty': newQty, 'selected': 1},
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    } else {
      await _db.transaction(
        (tx) async => tx.insert('cart_items', {
          'id': await _nextId(tx, 'C'),
          'user_id': _uid,
          'product_id': productId,
          'qty': qty,
          'size': size,
          'color': color,
          'selected': 1,
        }),
      );
    }
    return cart();
  }

  // Mengubah jumlah atau pilihan item keranjang
  Future<Json> updateCartItem(String itemId, {int? qty, bool? selected}) async {
    final rows = await _db.rawQuery(
      '''
      SELECT c.id, p.stock FROM cart_items c JOIN products p ON p.id = c.product_id
      WHERE c.id = ? AND c.user_id = ?''',
      [itemId, _uid],
    );
    if (rows.isEmpty) throw AppException('Item tidak ditemukan');
    if (qty != null) {
      if (qty < 1) throw AppException('Jumlah minimal 1');
      if (qty > (rows.first['stock'] as int)) throw AppException('Stok tidak mencukupi');
    }
    await _db.update(
      'cart_items',
      {'qty': ?qty, if (selected != null) 'selected': selected ? 1 : 0},
      where: 'id = ?',
      whereArgs: [itemId],
    );
    return cart();
  }

  // Menghapus item dari keranjang
  Future<Json> removeCartItem(String itemId) async {
    await _db.delete('cart_items', where: 'id = ? AND user_id = ?', whereArgs: [itemId, _uid]);
    return cart();
  }

  // Memilih atau membatalkan pilihan semua item keranjang
  Future<Json> selectAll(bool selected) async {
    await _db.update('cart_items', {'selected': selected ? 1 : 0}, where: 'user_id = ?', whereArgs: [_uid]);
    return cart();
  }

  // Wishlist

  // Mengambil ID produk di wishlist
  Set<String> wishlistIds() => _wishlist.idsFor(_uid);

  // Menambah atau menghapus produk dari wishlist
  Future<bool> toggleWishlist(String productId) => _wishlist.toggle(_uid, productId);

  // Mengambil data produk di wishlist
  Future<List<Json>> wishlistProducts() async {
    final ids = wishlistIds().toList();
    if (ids.isEmpty) return [];
    final marks = List.filled(ids.length, '?').join(',');
    final rows = await _db.rawQuery('$_productSelect WHERE p.id IN ($marks)', ids);
    return rows.map(_productOut).toList();
  }

  // Pesanan Pembeli

  // Membuat pesanan dari keranjang dalam satu transaksi, dipecah per toko
  Future<List<Json>> createOrder({
    String shippingMethod = 'regular',
    String paymentMethod = 'bank',
    String? voucherCode,
  }) async {
    final ship = shippingMethods.where((s) => s['id'] == shippingMethod).firstOrNull;
    final pay = paymentMethods.where((p) => p['id'] == paymentMethod).firstOrNull;
    if (ship == null) throw AppException('Metode pengiriman tidak valid');
    if (pay == null) throw AppException('Metode pembayaran tidak valid');

    final userRows = await _db.query('users', where: 'id = ?', whereArgs: [_uid]);
    final user = userRows.first;
    if ((user['address'] as String).trim().isEmpty) {
      throw AppException('Alamat pengiriman belum diisi');
    }

    final ids = await _db.transaction<List<String>>((tx) async {
      final items = await tx.rawQuery(
        '''
        SELECT c.id AS cart_id, c.qty, c.size, c.color, p.*, s.name AS store_name,
               s.active AS store_active, s.accept_new_orders,
               (SELECT banned FROM users WHERE id = s.owner_id) AS owner_banned
        FROM cart_items c
        JOIN products p ON p.id = c.product_id
        JOIN stores s ON s.id = p.store_id
        WHERE c.user_id = ? AND c.selected = 1''',
        [_uid],
      );
      if (items.isEmpty) throw AppException('Pilih minimal satu produk di keranjang');

      // Validasi stok dan status toko, lalu kelompokkan per toko
      final byStore = <String, List<Map<String, Object?>>>{};
      for (final it in items) {
        if (it['active'] != 1) throw AppException('"${it['name']}" sudah tidak tersedia');
        if (it['store_active'] != 1 || it['accept_new_orders'] != 1 || it['owner_banned'] == 1) {
          throw AppException('Toko "${it['store_name']}" sedang tidak menerima pesanan');
        }
        if ((it['qty'] as int) > (it['stock'] as int)) {
          throw AppException('Stok "${it['name']}" tidak mencukupi');
        }
        byStore.putIfAbsent(it['store_id'] as String, () => []).add(it);
      }

      final fee = ship['fee'] as int;
      final grandSubtotal = items.fold<int>(0, (s, i) => s + (i['price'] as int) * (i['qty'] as int));
      var discountLeft = 0;
      final code = (voucherCode ?? '').trim().toUpperCase();
      if (code.isNotEmpty) {
        final v = await tx.query('vouchers', where: 'code = ? AND active = 1', whereArgs: [code]);
        if (v.isEmpty) throw AppException('Voucher tidak ditemukan');
        discountLeft = _discountFor(v.first, grandSubtotal, fee * byStore.length);
      }

      final created = <String>[];
      for (final entry in byStore.entries) {
        final subtotal = entry.value.fold<int>(0, (s, i) => s + (i['price'] as int) * (i['qty'] as int));
        final discount = discountLeft.clamp(0, subtotal + fee);
        discountLeft -= discount;
        final orderId = await _nextId(tx, 'INV');
        await tx.insert('orders', {
          'id': orderId,
          'buyer_id': _uid,
          'store_id': entry.key,
          'recipient': user['name'],
          'phone': user['phone'],
          'address': user['address'],
          'shipping_method': ship['id'],
          'shipping_label': ship['label'],
          'payment_method': pay['id'],
          'payment_label': pay['label'],
          'subtotal': subtotal,
          'shipping_fee': fee,
          'discount': discount,
          'voucher_code': code.isEmpty ? null : code,
          'total': subtotal + fee - discount,
          'status': 'new',
          'created_at': _now(),
        });
        for (final i in entry.value) {
          await tx.insert('order_items', {
            'order_id': orderId,
            'product_id': i['id'],
            'name': i['name'],
            'category': i['category'],
            'image_url': i['image_url'],
            'price': i['price'],
            'qty': i['qty'],
            'size': i['size'],
            'color': i['color'],
          });
          // Kurangi stok dan tambah jumlah terjual
          await tx.rawUpdate('UPDATE products SET stock = stock - ?, sold = sold + ? WHERE id = ?', [
            i['qty'],
            i['qty'],
            i['id'],
          ]);
        }
        created.add(orderId);
      }
      await tx.delete('cart_items', where: 'user_id = ? AND selected = 1', whereArgs: [_uid]);
      return created;
    });
    return [for (final id in ids) await _order(id)];
  }

  // Membaca satu pesanan lengkap beserta itemnya
  Future<Json> _order(String id) async {
    final rows = await _db.rawQuery(
      '''
      SELECT o.*, u.name AS buyer_name, s.name AS store_name
      FROM orders o JOIN users u ON u.id = o.buyer_id JOIN stores s ON s.id = o.store_id
      WHERE o.id = ?''',
      [id],
    );
    if (rows.isEmpty) throw AppException('Pesanan tidak ditemukan');
    final o = rows.first;
    final items = await _db.query('order_items', where: 'order_id = ?', whereArgs: [id], orderBy: 'id');
    return {
      'id': o['id'],
      'buyerId': o['buyer_id'],
      'buyerName': o['buyer_name'],
      'storeId': o['store_id'],
      'storeName': o['store_name'],
      'address': {'recipient': o['recipient'], 'phone': o['phone'], 'address': o['address']},
      'shippingMethod': o['shipping_method'],
      'shippingLabel': o['shipping_label'],
      'paymentMethod': o['payment_method'],
      'paymentLabel': o['payment_label'],
      'subtotal': o['subtotal'],
      'shippingFee': o['shipping_fee'],
      'discount': o['discount'],
      'voucherCode': o['voucher_code'],
      'total': o['total'],
      'status': o['status'],
      'createdAt': o['created_at'],
      'items': [
        for (final i in items)
          {
            'productId': i['product_id'],
            'name': i['name'],
            'category': i['category'],
            'imageUrl': i['image_url'],
            'price': i['price'],
            'qty': i['qty'],
            'size': i['size'],
            'color': i['color'],
          },
      ],
    };
  }

  // Mengambil daftar pesanan sesuai filter status dan tanggal
  Future<List<Json>> _orders(String ownerColumn, String ownerId, {String? status, DateTime? from, DateTime? to}) async {
    final where = ['$ownerColumn = ?'];
    final args = <Object?>[ownerId];
    if (status != null && status.isNotEmpty) {
      where.add('status = ?');
      args.add(status);
    }
    if (from != null) {
      where.add('created_at >= ?');
      args.add(DateTime(from.year, from.month, from.day).toUtc().toIso8601String());
    }
    if (to != null) {
      where.add('created_at < ?');
      args.add(DateTime(to.year, to.month, to.day + 1).toUtc().toIso8601String());
    }
    final rows = await _db.query(
      'orders',
      columns: ['id'],
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'created_at DESC',
    );
    return [for (final r in rows) await _order(r['id'] as String)];
  }

  // Mengambil daftar pesanan pembeli
  Future<List<Json>> myOrders({String? status, DateTime? from, DateTime? to}) =>
      _orders('buyer_id', _uid, status: status, from: from, to: to);

  // Mengambil detail pesanan milik pembeli
  Future<Json> myOrder(String id) async {
    final o = await _order(id);
    if (o['buyerId'] != _uid) throw AppException('Pesanan tidak ditemukan');
    return o;
  }

  // Pembeli membatalkan pesanan
  Future<Json> cancelMyOrder(String id) async {
    final o = await myOrder(id);
    if (o['status'] != 'new') throw AppException('Pesanan sudah diproses, tidak bisa dibatalkan');
    await _db.transaction((tx) async {
      await _restock(tx, id);
      await tx.update('orders', {'status': 'cancelled'}, where: 'id = ?', whereArgs: [id]);
    });
    return _order(id);
  }

  // Pembeli menandai pesanan sudah diterima
  Future<Json> completeMyOrder(String id) async {
    final o = await myOrder(id);
    if (o['status'] != 'shipped') throw AppException('Pesanan belum dikirim');
    await _db.update('orders', {'status': 'completed'}, where: 'id = ?', whereArgs: [id]);
    return _order(id);
  }

  // Mengembalikan stok saat pesanan dibatalkan
  Future<void> _restock(DatabaseExecutor tx, String orderId) async {
    final items = await tx.query('order_items', where: 'order_id = ?', whereArgs: [orderId]);
    for (final i in items) {
      await tx.rawUpdate('UPDATE products SET stock = stock + ?, sold = MAX(sold - ?, 0) WHERE id = ?', [
        i['qty'],
        i['qty'],
        i['product_id'],
      ]);
    }
  }

  // Penjual

  // Mengambil baris toko milik penjual aktif
  Future<Map<String, Object?>> _myStoreRow() async {
    final u = await _db.query('users', columns: ['role', 'name'], where: 'id = ?', whereArgs: [_uid]);
    if (u.isEmpty || u.first['role'] != 'seller') throw AppException('Hanya untuk akun penjual');
    var rows = await _db.query('stores', where: 'owner_id = ?', whereArgs: [_uid]);
    if (rows.isEmpty) {
      await _db.transaction((tx) => _ensureStore(tx, _uid, u.first['name'] as String));
      rows = await _db.query('stores', where: 'owner_id = ?', whereArgs: [_uid]);
    }
    return rows.first;
  }

  // Mengambil data toko milik penjual aktif
  Future<Json> myStore() async => _storeOut(await _myStoreRow());

  // Mengambil statistik dashboard penjual
  Future<Json> sellerDashboard() async {
    final store = await _myStoreRow();
    final sid = store['id'];
    // Jumlah pesanan per status dengan GROUP BY
    final counts = await _db.rawQuery('SELECT status, COUNT(*) AS n FROM orders WHERE store_id = ? GROUP BY status', [
      sid,
    ]);
    // Menghitung jumlah pesanan dengan status tertentu
    int count(String s) => (counts.where((r) => r['status'] == s).firstOrNull?['n'] as int?) ?? 0;
    final revenue =
        Sqflite.firstIntValue(
          await _db.rawQuery(
            "SELECT COALESCE(SUM(subtotal), 0) FROM orders WHERE store_id = ? AND status = 'completed'",
            [sid],
          ),
        ) ??
        0;
    final products =
        Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM products WHERE store_id = ?', [sid])) ?? 0;
    return {
      'store': _storeOut(store),
      'newOrders': count('new'),
      'processing': count('processing'),
      'shipped': count('shipped'),
      'completed': count('completed'),
      'products': products,
      'revenue': revenue,
    };
  }

  // Mengubah pengaturan toko
  Future<Json> updateStore({
    String? name,
    String? description,
    String? logoUrl,
    bool? active,
    bool? acceptNewOrders,
  }) async {
    final store = await _myStoreRow();
    if (name != null && name.trim().length < 2) throw AppException('Nama toko wajib diisi');
    await _db.update(
      'stores',
      {
        if (name != null) 'name': name.trim(),
        'description': ?description,
        if (logoUrl != null) 'logo_url': logoUrl.trim().isEmpty ? null : logoUrl.trim(),
        if (active != null) 'active': active ? 1 : 0,
        if (acceptNewOrders != null) 'accept_new_orders': acceptNewOrders ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [store['id']],
    );
    return myStore();
  }

  // Mengambil daftar produk milik penjual
  Future<List<Json>> sellerProducts({String q = ''}) async {
    final store = await _myStoreRow();
    final rows = await _db.rawQuery(
      '$_productSelect WHERE p.store_id = ? AND p.name LIKE ? ORDER BY p.created_at DESC, p.id DESC',
      [store['id'], '%${q.trim()}%'],
    );
    return rows.map(_productOut).toList();
  }

  // Validasi input form produk lalu mengubahnya menjadi kolom tabel
  Map<String, Object?> _productValues(Json b, {required bool create}) {
    final v = <String, Object?>{};
    if (create || b.containsKey('name')) {
      final name = '${b['name'] ?? ''}'.trim();
      if (name.length < 2) throw AppException('Nama produk wajib diisi');
      v['name'] = name;
    }
    if (create || b.containsKey('price')) {
      final price = int.tryParse('${b['price']}');
      if (price == null || price < 1) throw AppException('Harga harus lebih dari 0');
      v['price'] = price;
    }
    if (create || b.containsKey('stock')) {
      final stock = int.tryParse('${b['stock']}');
      if (stock == null || stock < 0) throw AppException('Stok tidak valid');
      v['stock'] = stock;
    }
    if (create || b.containsKey('category')) {
      if (!categories.any((c) => c['id'] == b['category'])) throw AppException('Kategori tidak valid');
      v['category'] = b['category'];
    }
    if (b.containsKey('description')) v['description'] = '${b['description'] ?? ''}'.trim();
    if (b.containsKey('imageUrl')) {
      final u = '${b['imageUrl'] ?? ''}'.trim();
      v['image_url'] = u.isEmpty ? null : u;
    }
    if (b.containsKey('colors')) v['colors'] = _joinList(b['colors']);
    if (b.containsKey('sizes')) v['sizes'] = _joinList(b['sizes']);
    if (b['active'] is bool) v['active'] = b['active'] == true ? 1 : 0;
    return v;
  }

  // Menambah produk baru
  Future<Json> createProduct(Json body) async {
    final store = await _myStoreRow();
    final values = _productValues(body, create: true);
    final id = await _db.transaction((tx) async {
      final id = await _nextId(tx, 'P');
      await tx.insert('products', {...values, 'id': id, 'store_id': store['id'], 'created_at': _now()});
      return id;
    });
    return product(id);
  }

  // Memastikan produk milik toko penjual aktif
  Future<void> _assertOwnProduct(String id) async {
    final store = await _myStoreRow();
    final rows = await _db.query('products', where: 'id = ? AND store_id = ?', whereArgs: [id, store['id']]);
    if (rows.isEmpty) throw AppException('Produk tidak ditemukan');
  }

  // Mengubah data produk
  Future<Json> updateProduct(String id, Json body) async {
    await _assertOwnProduct(id);
    await _db.update('products', _productValues(body, create: false), where: 'id = ?', whereArgs: [id]);
    return product(id);
  }

  // Menghapus produk, riwayat pesanan tetap aman karena menyimpan salinan data
  Future<void> deleteProduct(String id) async {
    await _assertOwnProduct(id);
    await _db.delete('products', where: 'id = ?', whereArgs: [id]);
    await _wishlist.removeProduct(id);
  }

  // Mengambil daftar pesanan masuk ke toko
  Future<List<Json>> sellerOrders({String? status}) async {
    final store = await _myStoreRow();
    return _orders('store_id', store['id'] as String, status: status);
  }

  // Mengambil detail pesanan toko
  Future<Json> sellerOrder(String id) async {
    final store = await _myStoreRow();
    final o = await _order(id);
    if (o['storeId'] != store['id']) throw AppException('Pesanan tidak ditemukan');
    return o;
  }

  // Mengubah status pesanan oleh penjual
  Future<Json> setOrderStatus(String id, String status) async {
    final o = await sellerOrder(id);
    final allowed = sellerTransitions[o['status']] ?? const [];
    if (!allowed.contains(status)) {
      throw AppException('Tidak bisa mengubah status dari ${o['status']} ke $status');
    }
    await _db.transaction((tx) async {
      if (status == 'cancelled') await _restock(tx, id);
      await tx.update('orders', {'status': status}, where: 'id = ?', whereArgs: [id]);
    });
    return _order(id);
  }

  // Admin, Retur, dan Notifikasi

  // Alasan retur yang bisa dipilih pembeli
  static const returnReasons = [
    'Barang rusak',
    'Tidak sesuai deskripsi',
    'Salah ukuran atau warna',
    'Barang kurang atau tidak lengkap',
    'Lainnya',
  ];

  // Memastikan pengguna aktif adalah admin
  Future<void> _assertAdmin() async {
    final rows = await _db.query('users', columns: ['is_admin'], where: 'id = ?', whereArgs: [_uid]);
    if (rows.isEmpty || rows.first['is_admin'] != 1) throw AppException('Hanya untuk admin');
  }

  // Menyimpan notifikasi untuk satu pengguna
  Future<void> _notify(DatabaseExecutor tx, String userId, String title, String body, {String? returnId}) => tx.insert(
    'notifications',
    {'user_id': userId, 'title': title, 'body': body, 'return_id': returnId, 'created_at': _now()},
  );

  // Mengirim notifikasi ke semua admin
  Future<void> _notifyAdmins(DatabaseExecutor tx, String title, String body, {String? returnId}) async {
    final admins = await tx.query('users', columns: ['id'], where: 'is_admin = 1');
    for (final a in admins) {
      await _notify(tx, a['id'] as String, title, body, returnId: returnId);
    }
  }

  // Voucher Admin

  // Admin membuat voucher baru
  Future<void> createVoucher({
    required String code,
    required String type,
    required int value,
    required int maxDiscount,
    required int minSpend,
    String label = '',
  }) async {
    await _assertAdmin();
    code = code.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{3,20}$').hasMatch(code)) {
      throw AppException('Kode voucher 3-20 karakter, hanya huruf dan angka');
    }
    if (!['percent', 'fixed', 'shipping'].contains(type)) throw AppException('Jenis voucher tidak valid');
    if (value < 1) throw AppException('Nilai voucher harus lebih dari 0');
    if (type == 'percent' && value > 100) throw AppException('Persentase maksimal 100');
    if (maxDiscount < 1) throw AppException('Maksimal potongan harus lebih dari 0');
    if (minSpend < 0) throw AppException('Minimal belanja tidak valid');
    final exists = await _db.query('vouchers', where: 'code = ?', whereArgs: [code]);
    if (exists.isNotEmpty) throw AppException('Kode voucher sudah dipakai');
    final autoLabel = switch (type) {
      'percent' => 'Diskon $value% s/d ${rupiah(maxDiscount)}',
      'shipping' => 'Gratis ongkir s/d ${rupiah(maxDiscount)}',
      _ => 'Potongan ${rupiah(value)}',
    };
    await _db.insert('vouchers', {
      'code': code,
      'type': type,
      'value': value,
      'max_discount': type == 'fixed' ? value : maxDiscount,
      'min_spend': minSpend,
      'label': label.trim().isEmpty ? autoLabel : label.trim(),
      'active': 1,
    });
  }

  // Admin mengaktifkan atau menonaktifkan voucher
  Future<void> setVoucherActive(String code, bool active) async {
    await _assertAdmin();
    await _db.update('vouchers', {'active': active ? 1 : 0}, where: 'code = ?', whereArgs: [code]);
  }

  // Admin menghapus voucher
  Future<void> deleteVoucher(String code) async {
    await _assertAdmin();
    await _db.delete('vouchers', where: 'code = ?', whereArgs: [code]);
  }

  // Pengguna Admin

  // Mengambil daftar pengguna untuk admin dengan pencarian nama atau email
  Future<List<Json>> adminUsers({String q = ''}) async {
    await _assertAdmin();
    final like = '%${q.trim()}%';
    final rows = await _db.rawQuery(
      '''
      SELECT u.*, s.name AS store_name FROM users u
      LEFT JOIN stores s ON s.owner_id = u.id
      WHERE u.id != ? AND (u.name LIKE ? OR u.email LIKE ?)
      ORDER BY u.is_admin DESC, u.name''',
      [_uid, like, like],
    );
    return [
      for (final u in rows) {..._userOut(u), 'storeName': u['store_name']},
    ];
  }

  // Admin memblokir atau membuka blokir pengguna
  Future<void> setUserBanned(String userId, bool banned) async {
    await _assertAdmin();
    final rows = await _db.query('users', columns: ['is_admin'], where: 'id = ?', whereArgs: [userId]);
    if (rows.isEmpty) throw AppException('Pengguna tidak ditemukan');
    if (rows.first['is_admin'] == 1) throw AppException('Admin tidak bisa diblokir');
    await _db.update('users', {'banned': banned ? 1 : 0}, where: 'id = ?', whereArgs: [userId]);
  }

  // Retur

  static const _returnSelect = '''
    SELECT r.*, o.total AS order_total, o.status AS order_status, b.name AS buyer_name, s.name AS store_name,
           s.owner_id AS seller_id,
           (SELECT name FROM order_items WHERE order_id = r.order_id ORDER BY id LIMIT 1) AS item_name,
           (SELECT category FROM order_items WHERE order_id = r.order_id ORDER BY id LIMIT 1) AS item_category
    FROM returns r
    JOIN orders o ON o.id = r.order_id
    JOIN users b ON b.id = r.buyer_id
    JOIN stores s ON s.id = r.store_id''';

  // Mengubah baris returns menjadi data retur
  Json _returnOut(Map<String, Object?> r) => {
    'id': r['id'],
    'orderId': r['order_id'],
    'orderTotal': r['order_total'],
    'buyerId': r['buyer_id'],
    'buyerName': r['buyer_name'],
    'storeId': r['store_id'],
    'storeName': r['store_name'],
    'sellerId': r['seller_id'],
    'itemName': r['item_name'],
    'itemCategory': r['item_category'],
    'reason': r['reason'],
    'description': r['description'],
    'buyerPhoto': r['buyer_photo'],
    'status': r['status'],
    'sellerNote': r['seller_note'],
    'sellerPhoto': r['seller_photo'],
    'adminNote': r['admin_note'],
    'decidedBy': r['decided_by'],
    'trackingNo': r['tracking_no'],
    'refundAmount': r['refund_amount'],
    'createdAt': r['created_at'],
    'updatedAt': r['updated_at'],
  };

  // Pembeli mengajukan retur untuk pesanan yang sudah selesai
  Future<Json> requestReturn(
    String orderId, {
    required String reason,
    required String description,
    String? photo,
  }) async {
    final o = await myOrder(orderId);
    if (o['status'] != 'completed') throw AppException('Retur hanya untuk pesanan yang sudah selesai');
    if (!returnReasons.contains(reason)) throw AppException('Pilih alasan retur');
    if (description.trim().length < 10) throw AppException('Deskripsi minimal 10 karakter');
    if (photo == null || photo.isEmpty) throw AppException('Unggah foto bukti');
    final existing = await _db.query('returns', where: 'order_id = ?', whereArgs: [orderId]);
    if (existing.isNotEmpty) throw AppException('Pesanan ini sudah pernah diajukan retur');
    final id = await _db.transaction((tx) async {
      final id = await _nextId(tx, 'RET');
      await tx.insert('returns', {
        'id': id,
        'order_id': orderId,
        'buyer_id': _uid,
        'store_id': o['storeId'],
        'reason': reason,
        'description': description.trim(),
        'buyer_photo': photo,
        'status': 'requested',
        'created_at': _now(),
        'updated_at': _now(),
      });
      final store = await tx.query('stores', columns: ['owner_id'], where: 'id = ?', whereArgs: [o['storeId']]);
      await _notify(
        tx,
        store.first['owner_id'] as String,
        'Pengajuan retur baru',
        'Pesanan #$orderId diajukan retur: $reason.',
        returnId: id,
      );
      return id;
    });
    return returnDetail(id);
  }

  // Mengambil retur milik satu pesanan
  Future<Json?> returnForOrder(String orderId) async {
    final rows = await _db.rawQuery('$_returnSelect WHERE r.order_id = ?', [orderId]);
    return rows.isEmpty ? null : _returnOut(rows.first);
  }

  // Mengambil detail retur untuk pembeli, penjual terkait, atau admin
  Future<Json> returnDetail(String id) async {
    final rows = await _db.rawQuery('$_returnSelect WHERE r.id = ?', [id]);
    if (rows.isEmpty) throw AppException('Retur tidak ditemukan');
    final r = _returnOut(rows.first);
    final me = await _db.query('users', columns: ['is_admin'], where: 'id = ?', whereArgs: [_uid]);
    final isAdmin = me.isNotEmpty && me.first['is_admin'] == 1;
    if (!isAdmin && r['buyerId'] != _uid && r['sellerId'] != _uid) throw AppException('Retur tidak ditemukan');
    return r;
  }

  // Mengambil daftar retur milik pembeli aktif
  Future<List<Json>> myReturns() async {
    final rows = await _db.rawQuery('$_returnSelect WHERE r.buyer_id = ? ORDER BY r.updated_at DESC', [_uid]);
    return rows.map(_returnOut).toList();
  }

  // Mengambil daftar retur yang masuk ke toko penjual aktif
  Future<List<Json>> sellerReturns() async {
    final store = await _myStoreRow();
    final rows = await _db.rawQuery('$_returnSelect WHERE r.store_id = ? ORDER BY r.updated_at DESC', [store['id']]);
    return rows.map(_returnOut).toList();
  }

  // Mengambil daftar retur untuk admin
  Future<List<Json>> adminReturns({bool onlyEscalated = false}) async {
    await _assertAdmin();
    final rows = await _db.rawQuery(
      '$_returnSelect ${onlyEscalated ? "WHERE r.status IN ('escalated','received')" : ''} ORDER BY r.updated_at DESC',
    );
    return rows.map(_returnOut).toList();
  }

  // Penjual menyetujui retur atau menolaknya sehingga diteruskan ke admin
  Future<Json> sellerDecideReturn(String id, {required bool approve, String note = '', String? photo}) async {
    final r = await returnDetail(id);
    if (r['sellerId'] != _uid) throw AppException('Hanya penjual toko ini yang bisa memutuskan');
    if (r['status'] != 'requested') throw AppException('Retur ini sudah diproses');
    if (!approve && note.trim().length < 5) throw AppException('Tulis alasan penolakan');
    await _db.transaction((tx) async {
      await tx.update(
        'returns',
        {
          'status': approve ? 'approved' : 'escalated',
          'seller_note': note.trim().isEmpty ? null : note.trim(),
          'seller_photo': photo,
          'decided_by': approve ? 'seller' : null,
          'updated_at': _now(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      if (approve) {
        await _notify(
          tx,
          r['buyerId'],
          'Retur disetujui penjual',
          'Retur #$id disetujui. Kirim barang kembali lalu masukkan nomor resi.',
          returnId: id,
        );
      } else {
        await _notify(
          tx,
          r['buyerId'],
          'Retur diteruskan ke admin',
          'Penjual menolak retur #$id. Admin akan memeriksa bukti dari kedua pihak.',
          returnId: id,
        );
        await _notifyAdmins(
          tx,
          'Retur perlu keputusan',
          'Penjual menolak retur #$id untuk pesanan #${r['orderId']}.',
          returnId: id,
        );
      }
    });
    return returnDetail(id);
  }

  // Admin mengambil keputusan akhir atas retur yang ditolak penjual
  Future<Json> adminDecideReturn(String id, {required bool approve, required String reason}) async {
    await _assertAdmin();
    final r = await returnDetail(id);
    if (r['status'] != 'escalated') throw AppException('Retur ini tidak menunggu keputusan admin');
    if (reason.trim().length < 5) throw AppException('Tulis alasan keputusan');
    await _db.transaction((tx) async {
      await tx.update(
        'returns',
        {
          'status': approve ? 'approved' : 'rejected',
          'admin_note': reason.trim(),
          'decided_by': 'admin',
          'updated_at': _now(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      final title = approve ? 'Retur disetujui admin' : 'Retur ditolak admin';
      final body = approve
          ? 'Retur #$id disetujui. Alasan: ${reason.trim()}'
          : 'Retur #$id ditolak. Alasan: ${reason.trim()}';
      await _notify(tx, r['buyerId'], title, body, returnId: id);
      await _notify(tx, r['sellerId'], title, body, returnId: id);
    });
    return returnDetail(id);
  }

  // Pembeli memasukkan nomor resi pengiriman barang retur
  Future<Json> submitReturnShipping(String id, String trackingNo) async {
    final r = await returnDetail(id);
    if (r['buyerId'] != _uid) throw AppException('Hanya pembeli yang bisa mengirim barang retur');
    if (r['status'] != 'approved') throw AppException('Retur belum disetujui');
    if (trackingNo.trim().length < 5) throw AppException('Nomor resi tidak valid');
    await _db.transaction((tx) async {
      await tx.update(
        'returns',
        {'status': 'shipped', 'tracking_no': trackingNo.trim(), 'updated_at': _now()},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _notify(
        tx,
        r['sellerId'],
        'Barang retur dikirim',
        'Pembeli mengirim barang retur #$id. Resi: ${trackingNo.trim()}.',
        returnId: id,
      );
    });
    return returnDetail(id);
  }

  // Penjual mengonfirmasi barang retur sudah diterima, stok dikembalikan
  Future<Json> confirmReturnReceived(String id) async {
    final r = await returnDetail(id);
    if (r['sellerId'] != _uid) throw AppException('Hanya penjual toko ini yang bisa mengonfirmasi');
    if (r['status'] != 'shipped') throw AppException('Barang retur belum dikirim');
    await _db.transaction((tx) async {
      await tx.update('returns', {'status': 'received', 'updated_at': _now()}, where: 'id = ?', whereArgs: [id]);
      await _restock(tx, r['orderId']);
      await _notify(
        tx,
        r['buyerId'],
        'Barang retur diterima',
        'Penjual menerima barang retur #$id. Pengembalian dana sedang diproses.',
        returnId: id,
      );
      await _notifyAdmins(tx, 'Refund perlu diproses', 'Barang retur #$id sudah diterima penjual.', returnId: id);
    });
    return returnDetail(id);
  }

  // Admin memproses pengembalian dana sehingga retur selesai
  Future<Json> processRefund(String id) async {
    await _assertAdmin();
    final r = await returnDetail(id);
    if (r['status'] != 'received') throw AppException('Barang retur belum diterima penjual');
    await _db.transaction((tx) async {
      await tx.update(
        'returns',
        {'status': 'refunded', 'refund_amount': r['orderTotal'], 'updated_at': _now()},
        where: 'id = ?',
        whereArgs: [id],
      );
      final body = 'Dana ${rupiah(r['orderTotal'] as int)} untuk retur #$id sudah dikembalikan. Retur selesai.';
      await _notify(tx, r['buyerId'], 'Refund selesai', body, returnId: id);
      await _notify(tx, r['sellerId'], 'Refund selesai', body, returnId: id);
    });
    return returnDetail(id);
  }

  // Notifikasi

  // Mengambil notifikasi pengguna aktif, terbaru di atas
  Future<List<Json>> notifications() async {
    final rows = await _db.query('notifications', where: 'user_id = ?', whereArgs: [_uid], orderBy: 'id DESC');
    return [
      for (final n in rows)
        {
          'id': n['id'],
          'title': n['title'],
          'body': n['body'],
          'returnId': n['return_id'],
          'read': n['is_read'] == 1,
          'createdAt': n['created_at'],
        },
    ];
  }

  // Menghitung notifikasi yang belum dibaca
  Future<int> unreadNotificationCount() async {
    if (currentUserId == null) return 0;
    return Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) FROM notifications WHERE user_id = ? AND is_read = 0', [_uid]),
        ) ??
        0;
  }

  // Menandai semua notifikasi pengguna aktif sudah dibaca
  Future<void> markNotificationsRead() async {
    await _db.update('notifications', {'is_read': 1}, where: 'user_id = ? AND is_read = 0', whereArgs: [_uid]);
  }
}
