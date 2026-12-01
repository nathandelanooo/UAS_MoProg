// Penyimpanan key-value dengan SharedPreferences sesuai materi Pertemuan 10
// Dipakai untuk status onboarding, sesi login, email yang diingat, dan riwayat pencarian
// Rujukan: https://pub.dev/packages/shared_preferences

import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences {
  AppPreferences([SharedPreferencesAsync? prefs]) : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  // Nama key disatukan di sini agar tidak salah ketik
  static const kRememberedEmail = 'remembered_email';
  static const kSearchHistory = 'search_history';
  static const kOnboarded = 'onboarding_done';
  static const kSessionUserId = 'session_user_id';
  static const kRoleChosen = 'role_chosen';
  static const kLastCatalogSync = 'last_catalog_sync';

  // Mengecek apakah onboarding sudah pernah dilewati
  Future<bool> isOnboarded() async => await _prefs.getBool(kOnboarded) ?? false;
  // Menyimpan tanda onboarding sudah dilihat
  Future<void> setOnboarded() => _prefs.setBool(kOnboarded, true);

  // Mengambil ID pengguna yang sedang login
  Future<String?> getSessionUserId() => _prefs.getString(kSessionUserId);
  // Menyimpan ID pengguna yang sedang login
  Future<void> setSessionUserId(String id) => _prefs.setString(kSessionUserId, id);

  // Mengecek apakah pengguna sudah memilih peran pada sesi ini
  Future<bool> isRoleChosen() async => await _prefs.getBool(kRoleChosen) ?? false;
  // Menyimpan status peran sudah dipilih
  Future<void> setRoleChosen(bool value) => _prefs.setBool(kRoleChosen, value);

  // Mengambil waktu terakhir katalog disinkronkan dari API
  Future<String?> getLastCatalogSync() => _prefs.getString(kLastCatalogSync);
  // Menyimpan waktu terakhir sinkron katalog
  Future<void> setLastCatalogSync(DateTime t) => _prefs.setString(kLastCatalogSync, t.toIso8601String());

  // Mengambil email yang diingat di layar login
  Future<String?> getRememberedEmail() => _prefs.getString(kRememberedEmail);
  // Menyimpan atau menghapus email yang diingat
  Future<void> setRememberedEmail(String? email) =>
      email == null ? _prefs.remove(kRememberedEmail) : _prefs.setString(kRememberedEmail, email);

  // Jumlah maksimal riwayat pencarian
  static const maxSearchHistory = 8;
  // Mengambil riwayat pencarian
  Future<List<String>> getSearchHistory() async => await _prefs.getStringList(kSearchHistory) ?? [];

  // Menambah kata kunci ke riwayat pencarian
  Future<List<String>> addSearchHistory(String keyword) async {
    final k = keyword.trim();
    final list = await getSearchHistory();
    if (k.isEmpty) return list;
    list
      ..removeWhere((e) => e.toLowerCase() == k.toLowerCase())
      ..insert(0, k);
    final trimmed = list.take(maxSearchHistory).toList();
    await _prefs.setStringList(kSearchHistory, trimmed);
    return trimmed;
  }

  // Menghapus seluruh riwayat pencarian
  Future<void> clearSearchHistory() => _prefs.remove(kSearchHistory);

  // Menghapus data sesi saat logout, email dan riwayat pencarian tetap ada
  Future<void> clearSession() async {
    await _prefs.remove(kSessionUserId);
    await _prefs.remove(kRoleChosen);
  }
}
