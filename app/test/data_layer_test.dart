// Unit test lapisan data tanpa UI
// SQLite memakai database in-memory, Hive memakai folder sementara, dan API memakai MockClient

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shopyu/data/app_preferences.dart';
import 'package:shopyu/data/catalog_api.dart';
import 'package:shopyu/data/local_database.dart';
import 'package:shopyu/data/shop_repository.dart';
import 'package:shopyu/data/wishlist_box.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Respons tiruan DummyJSON berisi satu produk per kategori
http.Client fakeDummyJson() => MockClient((req) async {
  final slug = req.url.pathSegments.last;
  return http.Response(
    jsonEncode({
      'products': [
        {
          'id': slug.hashCode.abs() % 100000,
          'title': 'Remote $slug',
          'description': 'dari internet',
          'price': 9.99,
          'rating': 4.56,
          'stock': 7,
          'thumbnail': 'https://cdn.dummyjson.com/x.png',
          'reviews': [{}, {}],
        },
      ],
    }),
    200,
  );
});

// Menjalankan seluruh unit test lapisan data
void main() {
  late LocalDatabase local;
  late ShopRepository repo;
  late Directory hiveDir;

  setUpAll(() => sqfliteFfiInit());

  setUp(() async {
    hiveDir = await Directory.systemTemp.createTemp('hive_test');
    Hive.init(hiveDir.path);
    local = await LocalDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    repo = ShopRepository(local, await WishlistBox.open(), catalogApi: CatalogApi(client: fakeDummyJson()));
  });

  tearDown(() async {
    await local.close();
    await Hive.deleteFromDisk();
    await Hive.close();
    await hiveDir.delete(recursive: true);
  });

  // Login dan menjadikan pengguna aktif
  Future<void> loginAs(String email) async {
    final u = await repo.login(email, 'password123');
    repo.currentUserId = u['id'] as String;
  }

  group('Autentikasi (SQLite: tabel users)', () {
    test('login benar & salah', () async {
      expect((await repo.login('nathan@shopyu.id', 'password123'))['name'], 'Nathan Pratama');
      expect(() => repo.login('nathan@shopyu.id', 'salah'), throwsA(isA<AppException>()));
    });

    test('daftar, email duplikat ditolak, jadi penjual membuat toko', () async {
      final u = await repo.register('Budi', 'budi@x.com', 'rahasia1');
      expect(u['role'], 'buyer');
      expect(() => repo.register('Budi', 'BUDI@x.com', 'rahasia1'), throwsA(isA<AppException>()));
      repo.currentUserId = u['id'] as String;
      expect((await repo.setRole('seller'))['storeId'], isNotNull);
    });

    test('ubah profil termasuk tanggal lahir', () async {
      await loginAs('nathan@shopyu.id');
      final u = await repo.updateProfile(birthDate: '2001-05-17', phone: '0812');
      expect(u['birthDate'], '2001-05-17');
      expect(u['phone'], '0812');
    });
  });

  test('katalog: pencarian & filter kategori', () async {
    final all = await repo.products();
    final tas = await repo.products(category: 'Tas');
    expect(all.length, greaterThan(tas.length));
    expect(tas.every((p) => p['category'] == 'Tas'), isTrue);
    expect((await repo.products(q: 'hoodie')).single['id'], 'P101');
  });

  test('keranjang → checkout dengan voucher (transaksi) → penjual memproses', () async {
    await loginAs('nathan@shopyu.id');
    await repo.addToCart('P101', size: 'L', color: 'Hitam');
    final cart = await repo.addToCart('P102', qty: 2);
    expect(cart['subtotal'], 1300000 + 130000);
    expect(() => repo.addToCart('P103', qty: 99), throwsA(isA<AppException>()));

    expect((await repo.validateVoucher('shopyu50', 1430000, 15000))['discount'], 100000);

    final orders = await repo.createOrder(voucherCode: 'SHOPYU50');
    final order = orders.single;
    expect(order['total'], 1430000 + 15000 - 100000);
    expect(order['status'], 'new');
    expect((order['items'] as List).length, 2);
    expect((await repo.cart())['items'], isEmpty);
    expect((await repo.product('P101'))['stock'], 11);

    await loginAs('store@shopyu.id');
    final incoming = await repo.sellerOrders(status: 'new');
    expect(incoming.any((o) => o['id'] == order['id']), isTrue);
    expect(() => repo.setOrderStatus(order['id'], 'completed'), throwsA(isA<AppException>()));
    await repo.setOrderStatus(order['id'], 'processing');
    await repo.setOrderStatus(order['id'], 'shipped');

    await loginAs('nathan@shopyu.id');
    expect((await repo.completeMyOrder(order['id']))['status'], 'completed');
  });

  test('checkout gagal → rollback, stok & keranjang tidak berubah', () async {
    await loginAs('nathan@shopyu.id');
    await repo.addToCart('P105', qty: 3);
    // Penjual menutup toko sehingga checkout harus gagal
    await local.db.update('stores', {'accept_new_orders': 0});
    expect(() => repo.createOrder(), throwsA(isA<AppException>()));
    expect((await repo.product('P105'))['stock'], 35);
    expect((await repo.cart())['items'], hasLength(1));
  });

  test('batalkan pesanan mengembalikan stok', () async {
    await loginAs('nathan@shopyu.id');
    await repo.addToCart('P105', qty: 3);
    final id = (await repo.createOrder()).single['id'] as String;
    expect((await repo.product('P105'))['stock'], 32);
    expect((await repo.cancelMyOrder(id))['status'], 'cancelled');
    expect((await repo.product('P105'))['stock'], 35);
  });

  test('filter pesanan berdasarkan rentang tanggal', () async {
    await loginAs('nathan@shopyu.id');
    final now = DateTime.now();
    final all = await repo.myOrders();
    final lastTwoDays = await repo.myOrders(from: now.subtract(const Duration(days: 2)), to: now);
    expect(all.length, 3);
    expect(lastTwoDays.map((o) => o['id']), ['INV12345']);
  });

  test('CRUD produk penjual & hak akses', () async {
    await loginAs('nathan@shopyu.id');
    expect(() => repo.sellerProducts(), throwsA(isA<AppException>()));

    await loginAs('store@shopyu.id');
    final p = await repo.createProduct({
      'name': 'Hoodie Polos',
      'price': '350000',
      'stock': '10',
      'category': 'Pakaian',
      'sizes': 'M, L',
    });
    expect(p['sizes'], ['M', 'L']);
    final u = await repo.updateProduct(p['id'], {'active': false, 'price': 300000});
    expect(u['active'], false);
    expect(u['price'], 300000);
    expect((await repo.products(q: 'polos')).where((x) => x['id'] == p['id']), isEmpty);
    await repo.deleteProduct(p['id']);
    expect(() => repo.product(p['id']), throwsA(isA<AppException>()));
    expect((await repo.sellerDashboard())['newOrders'], 2);
  });

  test('foto produk dari file (data URI) tersimpan di SQLite', () async {
    await loginAs('store@shopyu.id');
    const photo =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
    final p = await repo.createProduct({
      'name': 'Kaos Foto',
      'price': 50000,
      'stock': 3,
      'category': 'Pakaian',
      'imageUrl': photo,
    });
    expect((await repo.product(p['id']))['imageUrl'], photo);
    // Pembeli melihat produk dan fotonya
    await loginAs('nathan@shopyu.id');
    expect((await repo.products(q: 'Kaos Foto')).single['imageUrl'], photo);
  });

  test('wishlist tersimpan di Hive per pengguna', () async {
    await loginAs('nathan@shopyu.id');
    expect(await repo.toggleWishlist('P101'), isTrue);
    expect(repo.wishlistIds(), {'P101'});
    expect((await repo.wishlistProducts()).single['name'], contains('Hoodie'));
    await loginAs('aulia@shopyu.id');
    expect(repo.wishlistIds(), isEmpty);
    await loginAs('nathan@shopyu.id');
    expect(await repo.toggleWishlist('P101'), isFalse);
    expect(repo.wishlistIds(), isEmpty);
  });

  test('impor katalog dari API internet ke SQLite (upsert)', () async {
    final before = (await repo.products()).length;
    final added = await repo.importRemoteCatalog();
    expect(added, CatalogApi.categoryMap.length);
    final remote = await repo.products(q: 'Remote');
    expect(remote.length, added);
    expect(remote.first['price'], 160000); // 9.99 USD dikali 16.000 lalu dibulatkan ke ribuan
    expect(remote.first['fromInternet'], isTrue);
    // Impor kedua tidak menduplikasi
    expect(await repo.importRemoteCatalog(), 0);
    expect((await repo.products()).length, before + added);
  });

  test('API gagal → CatalogApiException', () async {
    final api = CatalogApi(client: MockClient((_) async => http.Response('err', 500)));
    expect(api.fetchProducts(), throwsA(isA<CatalogApiException>()));
  });

  test('JSON rusak dari API → CatalogApiException (bukan crash)', () async {
    final api = CatalogApi(client: MockClient((_) async => http.Response('{bukan json', 200)));
    expect(api.fetchProducts(), throwsA(isA<CatalogApiException>()));
    final api2 = CatalogApi(client: MockClient((_) async => http.Response('{"products": "salah"}', 200)));
    expect(api2.fetchProducts(), throwsA(isA<CatalogApiException>()));
  });

  group('SharedPreferences', () {
    setUp(() => SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty());

    test('sesi, email diingat, riwayat pencarian', () async {
      final prefs = AppPreferences();
      expect(await prefs.isOnboarded(), isFalse);
      await prefs.setOnboarded();
      expect(await prefs.isOnboarded(), isTrue);

      await prefs.setSessionUserId('U101');
      await prefs.setRememberedEmail('nathan@shopyu.id');
      await prefs.clearSession();
      expect(await prefs.getSessionUserId(), isNull);
      expect(await prefs.getRememberedEmail(), 'nathan@shopyu.id'); // Email tetap diingat
      await prefs.setRememberedEmail(null);
      expect(await prefs.getRememberedEmail(), isNull);

      for (final k in ['hoodie', 'tas', 'HOODIE', 'a', 'b', 'c', 'd', 'e', 'f']) {
        await prefs.addSearchHistory(k);
      }
      final h = await prefs.getSearchHistory();
      expect(h.length, AppPreferences.maxSearchHistory);
      expect(h.first, 'f');
      expect(h.where((e) => e.toLowerCase() == 'hoodie').length, 1);
    });
  });

  group('Admin, retur, dan notifikasi', () {
    const photo = 'data:image/png;base64,iVBORw0KGgo=';

    test('admin login tanpa pilih peran, pengguna biasa bukan admin', () async {
      expect((await repo.login('admin@shopyu.id', 'password123'))['isAdmin'], true);
      expect((await repo.login('nathan@shopyu.id', 'password123'))['isAdmin'], false);
    });

    test('admin membuat, menonaktifkan, dan menghapus voucher', () async {
      await loginAs('nathan@shopyu.id');
      expect(
        () => repo.createVoucher(code: 'X1', type: 'fixed', value: 1, maxDiscount: 1, minSpend: 0),
        throwsA(isA<AppException>()),
      );
      await loginAs('admin@shopyu.id');
      await repo.createVoucher(code: 'uas20', type: 'percent', value: 20, maxDiscount: 50000, minSpend: 0);
      expect(
        () => repo.createVoucher(code: 'UAS20', type: 'fixed', value: 5, maxDiscount: 5, minSpend: 0),
        throwsA(isA<AppException>()),
      );
      expect((await repo.validateVoucher('UAS20', 100000, 15000))['discount'], 20000);
      await repo.setVoucherActive('UAS20', false);
      expect(() => repo.validateVoucher('UAS20', 100000, 15000), throwsA(isA<AppException>()));
      expect((await repo.vouchers()).any((v) => v['code'] == 'UAS20'), false);
      expect((await repo.vouchers(includeInactive: true)).any((v) => v['code'] == 'UAS20'), true);
      await repo.deleteVoucher('UAS20');
      expect((await repo.vouchers(includeInactive: true)).any((v) => v['code'] == 'UAS20'), false);
    });

    test('blokir pengguna: tidak bisa login dan produk tokonya disembunyikan', () async {
      await loginAs('nathan@shopyu.id');
      final before = (await repo.products()).length;
      await loginAs('admin@shopyu.id');
      expect(() => repo.setUserBanned('A001', true), throwsA(isA<AppException>()));
      await repo.setUserBanned('U102', true);
      expect(() => repo.login('store@shopyu.id', 'password123'), throwsA(isA<AppException>()));
      await loginAs('nathan@shopyu.id');
      expect(before, greaterThan(0));
      expect(await repo.products(), isEmpty);
      await loginAs('admin@shopyu.id');
      await repo.setUserBanned('U102', false);
      expect((await repo.login('store@shopyu.id', 'password123'))['banned'], false);
    });

    test('retur: penjual tolak, admin setujui, resi, diterima, refund', () async {
      await loginAs('nathan@shopyu.id');
      expect(
        () => repo.requestReturn('INV12344', reason: 'Barang rusak', description: 'Jahitan lepas semua', photo: photo),
        throwsA(isA<AppException>()),
        reason: 'pesanan belum selesai',
      );
      expect(
        () => repo.requestReturn('INV12343', reason: 'Barang rusak', description: 'Jahitan lepas', photo: null),
        throwsA(isA<AppException>()),
        reason: 'foto wajib',
      );
      final r = await repo.requestReturn(
        'INV12343',
        reason: 'Barang rusak',
        description: 'Jahitan lengan lepas',
        photo: photo,
      );
      expect(r['status'], 'requested');
      expect(
        () => repo.requestReturn('INV12343', reason: 'Barang rusak', description: 'Jahitan lengan lepas', photo: photo),
        throwsA(isA<AppException>()),
        reason: 'satu retur per pesanan',
      );
      final id = r['id'] as String;

      await loginAs('aulia@shopyu.id');
      expect(() => repo.returnDetail(id), throwsA(isA<AppException>()), reason: 'bukan pihak terkait');

      await loginAs('store@shopyu.id');
      expect(await repo.unreadNotificationCount(), 1);
      expect(() => repo.sellerDecideReturn(id, approve: false), throwsA(isA<AppException>()), reason: 'alasan wajib');
      expect(
        (await repo.sellerDecideReturn(id, approve: false, note: 'Barang dikirim dalam kondisi baik'))['status'],
        'escalated',
      );

      await loginAs('admin@shopyu.id');
      expect((await repo.adminReturns()).single['id'], id);
      expect(
        (await repo.adminDecideReturn(id, approve: true, reason: 'Foto pembeli menunjukkan jahitan lepas'))['status'],
        'approved',
      );

      await loginAs('nathan@shopyu.id');
      expect((await repo.submitReturnShipping(id, 'JNE123456789'))['trackingNo'], 'JNE123456789');

      final stock = (await repo.product('P106'))['stock'] as int;
      await loginAs('store@shopyu.id');
      expect((await repo.confirmReturnReceived(id))['status'], 'received');
      expect((await repo.product('P106'))['stock'], stock + 1);

      await loginAs('admin@shopyu.id');
      final done = await repo.processRefund(id);
      expect(done['status'], 'refunded');
      expect(done['refundAmount'], done['orderTotal']);

      await loginAs('nathan@shopyu.id');
      final notes = await repo.notifications();
      expect(notes.map((n) => n['title']), contains('Refund selesai'));
      expect(await repo.unreadNotificationCount(), notes.length);
      await repo.markNotificationsRead();
      expect(await repo.unreadNotificationCount(), 0);
    });

    test('retur disetujui langsung oleh penjual', () async {
      await loginAs('nathan@shopyu.id');
      final r = await repo.requestReturn(
        'INV12343',
        reason: 'Salah ukuran atau warna',
        description: 'Ukuran L terlalu kecil',
        photo: photo,
      );
      await loginAs('store@shopyu.id');
      expect((await repo.sellerReturns()).single['id'], r['id']);
      final ok = await repo.sellerDecideReturn(r['id'] as String, approve: true);
      expect(ok['status'], 'approved');
      expect(ok['decidedBy'], 'seller');
      await loginAs('admin@shopyu.id');
      expect(
        () => repo.adminDecideReturn(r['id'] as String, approve: false, reason: 'tidak perlu'),
        throwsA(isA<AppException>()),
        reason: 'admin hanya untuk retur yang ditolak penjual',
      );
    });
  });
}
