// Menyambungkan API internet dengan penyimpanan lokal
// Data dari API ditulis ke SQLite lalu dibaca ulang, jadi katalog tetap tampil saat offline

import 'app_preferences.dart';
import 'catalog_api.dart';
import 'shop_repository.dart';

class CatalogSync {
  CatalogSync(this.repo, this.prefs);
  final ShopRepository repo;
  final AppPreferences prefs;

  /// Mengunduh katalog bila belum pernah atau bila dipaksa, gagal dengan [CatalogApiException] saat offline
  Future<int?> sync({bool force = false}) async {
    if (!force && await prefs.getLastCatalogSync() != null) return null;
    final added = await repo.importRemoteCatalog();
    await prefs.setLastCatalogSync(DateTime.now());
    return added;
  }
}
