// ShopYu, aplikasi e-commerce pembeli, penjual, dan admin dengan Flutter
// Data memakai SQLite, SharedPreferences, Hive, dan REST API DummyJSON

import 'package:flutter/semantics.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'data/app_preferences.dart';
import 'data/local_database.dart';
import 'data/shop_repository.dart';
import 'data/wishlist_box.dart';
import 'screens/admin/admin_screens.dart';
import 'screens/auth/auth_screens.dart';
import 'screens/buyer/buyer_shell.dart';
import 'screens/seller/seller_screens.dart';
import 'state/app_state.dart';

// Titik awal aplikasi
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Untuk otomasi browser saat pengujian dengan flutter build web --dart-define=E2E=true
  if (const bool.fromEnvironment('E2E')) SemanticsBinding.instance.ensureSemantics();

  // Inisialisasi Hive dan buka box sebelum dipakai
  await Hive.initFlutter();
  final wishlist = await WishlistBox.open();

  // Buka database SQLite, dibuat dan diisi data awal pada pemakaian pertama
  final database = await LocalDatabase.open();

  // Repository memusatkan semua akses data
  final repo = ShopRepository(database, wishlist);
  runApp(ShopYuApp(repo: repo, prefs: AppPreferences()));
}

class ShopYuApp extends StatelessWidget {
  const ShopYuApp({super.key, required this.repo, required this.prefs});
  final ShopRepository repo;
  final AppPreferences prefs;

  // Menyusun MaterialApp dan tema
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ShopRepository>.value(value: repo),
        Provider<AppPreferences>.value(value: prefs),
        ChangeNotifierProvider(create: (_) => AuthState(repo, prefs)..bootstrap()),
        ChangeNotifierProvider(create: (_) => CartState(repo)),
        ChangeNotifierProvider(create: (_) => WishlistState(repo)),
      ],
      child: MaterialApp(
        title: 'ShopYu',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        // Bahasa Indonesia untuk widget bawaan seperti kalender dan dialog
        locale: const Locale('id'),
        supportedLocales: const [Locale('id'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const RootGate(),
      ),
    );
  }
}

// Alur awal aplikasi dari splash, onboarding, login, pilih peran, sampai halaman utama
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  // Memilih halaman sesuai status login dan peran
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final Widget page = switch (auth.status) {
      AuthStatus.loading => const SplashScreen(),
      AuthStatus.onboarding => const OnboardingScreen(),
      AuthStatus.signedOut => const LoginScreen(),
      AuthStatus.needsRole => const RoleScreen(),
      AuthStatus.signedIn when auth.user!.isAdmin => AdminShell(key: ValueKey('admin-${auth.user!.id}')),
      AuthStatus.signedIn =>
        auth.user!.isSeller
            ? SellerShell(key: ValueKey('seller-${auth.user!.id}'))
            : BuyerShell(key: ValueKey('buyer-${auth.user!.id}')),
    };
    return AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: page);
  }
}
