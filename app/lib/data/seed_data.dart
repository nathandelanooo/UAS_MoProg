// Data awal yang dimasukkan ke SQLite saat database pertama kali dibuat
// Akun demo dengan password password123: nathan@shopyu.id dan aulia@shopyu.id (pembeli), store@shopyu.id (penjual)

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

// Membuat hash password dengan salt (SHA-256)
String hashPassword(String password, String salt) => sha256.convert(utf8.encode('$salt:$password')).toString();

// Mengisi data awal pengguna, toko, produk, voucher, dan pesanan
Future<void> insertSeedData(DatabaseExecutor db) async {
  const salt = 'shopyuseedsalt01';
  final now = DateTime.now().toUtc();
  // Menghitung tanggal beberapa hari yang lalu
  String daysAgo(int d) => now.subtract(Duration(days: d)).toIso8601String();

  final batch = (db as Database).batch();

  for (final c in {'U': 103, 'S': 101, 'P': 108, 'C': 100, 'INV': 12347}.entries) {
    batch.insert('counters', {'prefix': c.key, 'value': c.value});
  }

  // Pengguna
  void user(String id, String name, String email, String phone, String address, String role) => batch.insert('users', {
    'id': id,
    'name': name,
    'email': email,
    'phone': phone,
    'address': address,
    'role': role,
    'salt': salt,
    'password_hash': hashPassword('password123', salt),
  });
  user('U101', 'Nathan Pratama', 'nathan@shopyu.id', '+62 812-3456-7890', 'Jl. Melati No. 12, Bandung', 'buyer');
  user('U102', 'Nathan Store', 'store@shopyu.id', '+62 811-0000-1111', 'Jl. Braga No. 1, Bandung', 'seller');
  user('U103', 'Aulia Sari', 'aulia@shopyu.id', '+62 813-2222-3333', 'Jl. Dago No. 7, Bandung', 'buyer');

  batch.insert('stores', {
    'id': 'S101',
    'owner_id': 'U102',
    'name': 'ShopYu Official Store',
    'description': 'Toko fashion & lifestyle terpercaya.',
    'active': 1,
    'accept_new_orders': 1,
    'rating': 4.9,
    'rating_count': 120,
  });

  // Produk
  final products = <String, Map<String, Object?>>{};
  // Menambah satu produk contoh
  void product(
    String id,
    String name,
    String category,
    int price,
    int stock,
    double rating,
    int reviews,
    String description, {
    String colors = '',
    String sizes = '',
  }) {
    final row = {
      'id': id,
      'store_id': 'S101',
      'name': name,
      'category': category,
      'price': price,
      'stock': stock,
      'rating': rating,
      'review_count': reviews,
      'sold': reviews * 3,
      'description': description,
      'colors': colors,
      'sizes': sizes,
      'active': 1,
      'created_at': now.toIso8601String(),
    };
    products[id] = row;
    batch.insert('products', row);
  }

  product(
    'P101',
    'Hoodie Adidas Kit 3-Stripes',
    'Pakaian',
    1300000,
    12,
    4.8,
    324,
    'Hoodie fleece lembut dengan aksen 3-Stripes ikonik. Nyaman dipakai harian.',
    colors: 'Hitam,Abu-abu,Krem',
    sizes: 'S,M,L,XL',
  );
  product(
    'P102',
    'Kaos Polos Real Heavy Goods',
    'Pakaian',
    65000,
    50,
    4.7,
    210,
    'Kaos katun combed 24s, tebal dan adem.',
    colors: 'Putih,Hitam',
    sizes: 'S,M,L,XL',
  );
  product(
    'P103',
    'Huawei Watch Fit 5',
    'Elektronik',
    1999000,
    6,
    4.9,
    88,
    'Smartwatch tipis dengan layar AMOLED dan baterai hingga 10 hari.',
    colors: 'Hitam,Hijau',
  );
  product(
    'P104',
    'Sneakers Runner Pro',
    'Sepatu',
    749000,
    20,
    4.6,
    156,
    'Sepatu lari ringan dengan sol empuk.',
    colors: 'Putih,Hitam',
    sizes: '39,40,41,42,43',
  );
  product(
    'P105',
    'Tote Bag Canvas',
    'Tas',
    120000,
    35,
    4.5,
    64,
    'Tas kanvas tebal muat laptop 14 inci.',
    colors: 'Krem,Hitam',
  );
  product(
    'P106',
    'Jaket Denim Classic',
    'Pakaian',
    349000,
    15,
    4.7,
    98,
    'Jaket denim washed dengan potongan regular fit.',
    colors: 'Biru',
    sizes: 'M,L,XL',
  );
  product(
    'P107',
    'Earbuds Wireless X2',
    'Elektronik',
    299000,
    40,
    4.4,
    300,
    'TWS dengan noise cancelling dan case pengisian cepat.',
    colors: 'Putih,Hitam',
  );
  product(
    'P108',
    'Ransel Urban 25L',
    'Tas',
    279000,
    18,
    4.8,
    120,
    'Ransel tahan air dengan kompartemen laptop.',
    colors: 'Hitam,Abu-abu',
  );

  // Voucher
  void voucher(String code, String type, int value, int max, int min, String label) => batch.insert('vouchers', {
    'code': code,
    'type': type,
    'value': value,
    'max_discount': max,
    'min_spend': min,
    'label': label,
  });
  voucher('SHOPYU50', 'percent', 50, 100000, 100000, 'Diskon 50% s/d Rp100rb');
  voucher('ONGKIR', 'shipping', 15000, 15000, 0, 'Gratis ongkir s/d Rp15rb');
  voucher('HEMAT10', 'fixed', 10000, 10000, 50000, 'Potongan Rp10rb');

  // Contoh pesanan
  void order(
    String id,
    String buyerId,
    String name,
    String phone,
    String address,
    String status,
    int ago,
    List<(String, int, String?, String?)> items,
  ) {
    var subtotal = 0;
    for (final (pid, qty, _, _) in items) {
      subtotal += (products[pid]!['price'] as int) * qty;
    }
    // Baris orders harus ada dulu sebelum order_items karena foreign key aktif
    batch.insert('orders', {
      'id': id,
      'buyer_id': buyerId,
      'store_id': 'S101',
      'recipient': name,
      'phone': phone,
      'address': address,
      'shipping_method': 'regular',
      'shipping_label': 'Reguler (2-4 hari)',
      'payment_method': 'bank',
      'payment_label': 'Transfer Bank',
      'subtotal': subtotal,
      'shipping_fee': 15000,
      'discount': 0,
      'total': subtotal + 15000,
      'status': status,
      'created_at': daysAgo(ago),
    });
    for (final (pid, qty, size, color) in items) {
      final pr = products[pid]!;
      batch.insert('order_items', {
        'order_id': id,
        'product_id': pid,
        'name': pr['name'],
        'category': pr['category'],
        'price': pr['price'],
        'qty': qty,
        'size': size,
        'color': color,
      });
    }
  }

  const nathan = ('U101', 'Nathan Pratama', '+62 812-3456-7890', 'Jl. Melati No. 12, Bandung');
  const aulia = ('U103', 'Aulia Sari', '+62 813-2222-3333', 'Jl. Dago No. 7, Bandung');
  order('INV12343', nathan.$1, nathan.$2, nathan.$3, nathan.$4, 'completed', 10, [('P106', 1, 'L', 'Biru')]);
  order('INV12344', nathan.$1, nathan.$2, nathan.$3, nathan.$4, 'shipped', 3, [('P102', 1, 'M', 'Hitam')]);
  order('INV12345', nathan.$1, nathan.$2, nathan.$3, nathan.$4, 'processing', 1, [
    ('P101', 1, 'L', 'Hitam'),
    ('P102', 1, 'L', 'Putih'),
  ]);
  order('INV12346', aulia.$1, aulia.$2, aulia.$3, aulia.$4, 'new', 0, [('P102', 1, 'M', 'Putih')]);
  order('INV12347', aulia.$1, aulia.$2, aulia.$3, aulia.$4, 'new', 0, [('P106', 1, 'XL', 'Biru')]);

  await batch.commit(noResult: true);
}

// Menambah akun admin bawaan (admin@shopyu.id, password password123)
Future<void> insertAdminSeed(DatabaseExecutor db) async {
  const salt = 'shopyuadminsalt1';
  await db.insert('users', {
    'id': 'A001',
    'name': 'Admin ShopYu',
    'email': 'admin@shopyu.id',
    'phone': '',
    'address': '',
    'role': 'buyer',
    'is_admin': 1,
    'salt': salt,
    'password_hash': hashPassword('password123', salt),
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  await db.insert('counters', {'prefix': 'RET', 'value': 100}, conflictAlgorithm: ConflictAlgorithm.ignore);
}
