// Mengambil katalog produk dari API publik DummyJSON dengan package http
// Endpoint: GET https://dummyjson.com/products/category/{slug}?limit={n}

import 'dart:convert';

import 'package:http/http.dart' as http;

// Produk hasil unduhan API yang sudah diubah ke format ShopYu
class RemoteProduct {
  RemoteProduct({
    required this.remoteId,
    required this.name,
    required this.description,
    required this.category,
    required this.price,
    required this.stock,
    required this.rating,
    required this.reviewCount,
    required this.imageUrl,
    required this.sizes,
  });

  final int remoteId;
  final String name;
  final String description;
  final String category; // Kategori ShopYu: Pakaian, Sepatu, Tas, atau Elektronik
  final int price; // Harga dalam Rupiah
  final int stock;
  final double rating;
  final int reviewCount;
  final String? imageUrl;
  final String sizes;
}

class CatalogApi {
  CatalogApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const baseUrl = 'https://dummyjson.com';

  // Kurs sederhana dari USD ke Rupiah
  static const usdToIdr = 16000;

  // Pemetaan kategori DummyJSON ke kategori ShopYu
  static const categoryMap = {
    'mens-shirts': 'Pakaian',
    'tops': 'Pakaian',
    'mens-shoes': 'Sepatu',
    'womens-shoes': 'Sepatu',
    'womens-bags': 'Tas',
    'smartphones': 'Elektronik',
    'mens-watches': 'Elektronik',
  };

  static const _defaultSizes = {'Pakaian': 'S,M,L,XL', 'Sepatu': '39,40,41,42,43'};

  // Mengunduh produk dari semua kategori
  Future<List<RemoteProduct>> fetchProducts({int perCategory = 4}) async {
    final results = <RemoteProduct>[];
    for (final entry in categoryMap.entries) {
      final uri = Uri.parse('$baseUrl/products/category/${entry.key}?limit=$perCategory');
      http.Response res;
      try {
        res = await _client.get(uri).timeout(const Duration(seconds: 8));
      } catch (e) {
        throw CatalogApiException('Tidak dapat terhubung ke internet');
      }
      if (res.statusCode != 200) {
        throw CatalogApiException('Server katalog membalas ${res.statusCode}');
      }
      // JSON yang rusak dianggap gagal agar ditangani sama seperti saat offline
      try {
        results.addAll(parseCategory(res.body, entry.value));
      } on FormatException {
        throw CatalogApiException('Format data katalog tidak valid');
      } on TypeError {
        throw CatalogApiException('Format data katalog tidak valid');
      }
    }
    return results;
  }

  // Mengubah body JSON menjadi daftar RemoteProduct
  static List<RemoteProduct> parseCategory(String body, String shopCategory) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final list = (json['products'] as List? ?? const []).cast<Map<String, dynamic>>();
    return [
      for (final p in list)
        RemoteProduct(
          remoteId: (p['id'] as num).toInt(),
          name: (p['title'] ?? '').toString(),
          description: (p['description'] ?? '').toString(),
          category: shopCategory,
          // Harga dibulatkan ke ribuan terdekat, minimal Rp1.000
          price: (((p['price'] as num? ?? 1) * usdToIdr) / 1000).round().clamp(1, 1 << 31) * 1000,
          stock: (p['stock'] as num? ?? 0).toInt(),
          rating: ((p['rating'] as num? ?? 0) * 10).round() / 10,
          reviewCount: (p['reviews'] as List?)?.length ?? 0,
          imageUrl: p['thumbnail'] as String?,
          sizes: _defaultSizes[shopCategory] ?? '',
        ),
    ];
  }
}

class CatalogApiException implements Exception {
  CatalogApiException(this.message);
  final String message;
  // Pesan error saat API katalog gagal
  @override
  String toString() => message;
}
