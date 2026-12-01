// Penyimpanan relasional dengan SQLite (package sqflite) sesuai materi Pertemuan 10
// Kelas ini hanya membuka database dan membuat skema, operasi CRUD ada di ShopRepository
// Rujukan: https://pub.dev/packages/sqflite

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'seed_data.dart';

class LocalDatabase {
  LocalDatabase._(this.db);

  // Koneksi SQLite yang sudah terbuka
  final Database db;

  static const fileName = 'shopyu.db';
  static const version = 2;

  // Membuka atau membuat file database shopyu.db
  static Future<LocalDatabase> open({DatabaseFactory? factory, String? path}) async {
    // Di web, sqflite memakai implementasi WebAssembly (sqflite_common_ffi_web)
    final f = factory ?? (kIsWeb ? databaseFactoryFfiWeb : databaseFactory);
    final dbPath = path ?? (kIsWeb ? fileName : p.join(await f.getDatabasesPath(), fileName));
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        // Aktifkan foreign key agar relasi antar tabel ditegakkan SQLite
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await _createSchema(db);
          await insertSeedData(db);
          await _migrateV2(db);
        },
        // Database lama (versi 1) di perangkat pengguna ikut ditingkatkan
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) await _migrateV2(db);
        },
      ),
    );
    return LocalDatabase._(db);
  }

  // Membuat skema tabel versi 1
  static Future<void> _createSchema(Database db) async {
    final batch = db.batch();

    // Penghitung untuk membuat ID berprefiks, mis. P101, INV12348
    batch.execute('''
      CREATE TABLE counters (
        prefix TEXT PRIMARY KEY,
        value  INTEGER NOT NULL
      )''');

    batch.execute('''
      CREATE TABLE users (
        id            TEXT PRIMARY KEY,
        name          TEXT NOT NULL,
        email         TEXT NOT NULL UNIQUE,
        phone         TEXT NOT NULL DEFAULT '',
        address       TEXT NOT NULL DEFAULT '',
        birth_date    TEXT,
        role          TEXT NOT NULL CHECK (role IN ('buyer','seller')),
        salt          TEXT NOT NULL,
        password_hash TEXT NOT NULL
      )''');

    batch.execute('''
      CREATE TABLE stores (
        id                 TEXT PRIMARY KEY,
        owner_id           TEXT NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
        name               TEXT NOT NULL,
        description        TEXT NOT NULL DEFAULT '',
        logo_url           TEXT,
        active             INTEGER NOT NULL DEFAULT 1,
        accept_new_orders  INTEGER NOT NULL DEFAULT 1,
        rating             REAL NOT NULL DEFAULT 0,
        rating_count       INTEGER NOT NULL DEFAULT 0
      )''');

    batch.execute('''
      CREATE TABLE products (
        id           TEXT PRIMARY KEY,
        store_id     TEXT NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
        remote_id    INTEGER UNIQUE,           -- ID produk dari API internet (dummyjson)
        name         TEXT NOT NULL,
        description  TEXT NOT NULL DEFAULT '',
        category     TEXT NOT NULL,
        price        INTEGER NOT NULL CHECK (price > 0),
        stock        INTEGER NOT NULL CHECK (stock >= 0),
        rating       REAL NOT NULL DEFAULT 0,
        review_count INTEGER NOT NULL DEFAULT 0,
        sold         INTEGER NOT NULL DEFAULT 0,
        colors       TEXT NOT NULL DEFAULT '', -- dipisah koma, mis. "Hitam,Putih"
        sizes        TEXT NOT NULL DEFAULT '',
        image_url    TEXT,
        active       INTEGER NOT NULL DEFAULT 1,
        created_at   TEXT NOT NULL
      )''');
    // Index untuk pencarian per kategori dan per toko
    batch.execute('CREATE INDEX idx_products_category ON products(category)');
    batch.execute('CREATE INDEX idx_products_store ON products(store_id)');

    batch.execute('''
      CREATE TABLE cart_items (
        id         TEXT PRIMARY KEY,
        user_id    TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        product_id TEXT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
        qty        INTEGER NOT NULL CHECK (qty > 0),
        size       TEXT,
        color      TEXT,
        selected   INTEGER NOT NULL DEFAULT 1
      )''');

    batch.execute('''
      CREATE TABLE vouchers (
        code         TEXT PRIMARY KEY,
        type         TEXT NOT NULL CHECK (type IN ('percent','fixed','shipping')),
        value        INTEGER NOT NULL,
        max_discount INTEGER NOT NULL,
        min_spend    INTEGER NOT NULL,
        label        TEXT NOT NULL
      )''');

    batch.execute('''
      CREATE TABLE orders (
        id              TEXT PRIMARY KEY,
        buyer_id        TEXT NOT NULL REFERENCES users(id),
        store_id        TEXT NOT NULL REFERENCES stores(id),
        recipient       TEXT NOT NULL,
        phone           TEXT NOT NULL,
        address         TEXT NOT NULL,
        shipping_method TEXT NOT NULL,
        shipping_label  TEXT NOT NULL,
        payment_method  TEXT NOT NULL,
        payment_label   TEXT NOT NULL,
        subtotal        INTEGER NOT NULL,
        shipping_fee    INTEGER NOT NULL,
        discount        INTEGER NOT NULL DEFAULT 0,
        voucher_code    TEXT,
        total           INTEGER NOT NULL,
        status          TEXT NOT NULL
                        CHECK (status IN ('new','processing','shipped','completed','cancelled')),
        created_at      TEXT NOT NULL
      )''');
    batch.execute('CREATE INDEX idx_orders_buyer ON orders(buyer_id, created_at)');
    batch.execute('CREATE INDEX idx_orders_store ON orders(store_id, status)');

    // Salinan nama dan harga produk agar riwayat pesanan tidak berubah saat produk diedit
    batch.execute('''
      CREATE TABLE order_items (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id   TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
        product_id TEXT NOT NULL,
        name       TEXT NOT NULL,
        category   TEXT NOT NULL,
        image_url  TEXT,
        price      INTEGER NOT NULL,
        qty        INTEGER NOT NULL,
        size       TEXT,
        color      TEXT
      )''');

    await batch.commit(noResult: true);
  }

  // Migrasi skema versi 2 untuk admin, blokir, voucher aktif, retur, dan notifikasi
  static Future<void> _migrateV2(Database db) async {
    final batch = db.batch();
    batch.execute('ALTER TABLE users ADD COLUMN is_admin INTEGER NOT NULL DEFAULT 0');
    batch.execute('ALTER TABLE users ADD COLUMN banned INTEGER NOT NULL DEFAULT 0');
    batch.execute('ALTER TABLE vouchers ADD COLUMN active INTEGER NOT NULL DEFAULT 1');

    // Tabel pengajuan retur beserta statusnya
    batch.execute('''
      CREATE TABLE returns (
        id            TEXT PRIMARY KEY,
        order_id      TEXT NOT NULL UNIQUE REFERENCES orders(id) ON DELETE CASCADE,
        buyer_id      TEXT NOT NULL REFERENCES users(id),
        store_id      TEXT NOT NULL REFERENCES stores(id),
        reason        TEXT NOT NULL,
        description   TEXT NOT NULL,
        buyer_photo   TEXT,
        status        TEXT NOT NULL
                      CHECK (status IN ('requested','escalated','approved','rejected','shipped','received','refunded')),
        seller_note   TEXT,
        seller_photo  TEXT,
        admin_note    TEXT,
        decided_by    TEXT,
        tracking_no   TEXT,
        refund_amount INTEGER,
        created_at    TEXT NOT NULL,
        updated_at    TEXT NOT NULL
      )''');
    batch.execute('CREATE INDEX idx_returns_store ON returns(store_id, status)');

    batch.execute('''
      CREATE TABLE notifications (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id    TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        title      TEXT NOT NULL,
        body       TEXT NOT NULL,
        return_id  TEXT,
        is_read    INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )''');
    batch.execute('CREATE INDEX idx_notifications_user ON notifications(user_id, is_read)');
    await batch.commit(noResult: true);
    await insertAdminSeed(db);
  }

  // Menutup koneksi database
  Future<void> close() => db.close();
}
