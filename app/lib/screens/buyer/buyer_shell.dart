import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/app_preferences.dart';
import '../../data/catalog_api.dart';
import '../../data/catalog_sync.dart';
import '../../data/shop_repository.dart';
import '../../state/app_state.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../common/account_screens.dart';
import 'cart_checkout.dart';
import 'product_screens.dart';
import '../common/return_screens.dart';

class BuyerShell extends StatefulWidget {
  const BuyerShell({super.key});
  // Membuat state BuyerShell
  @override
  State<BuyerShell> createState() => _BuyerShellState();
}

class _BuyerShellState extends State<BuyerShell> {
  int _tab = 0;

  // Memuat keranjang dan wishlist saat pertama dibuka
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CartState>().load().catchError((_) {});
      context.read<WishlistState>().load().catchError((_) {});
    });
  }

  // Menampilkan tab pembeli dan navigasi bawah
  @override
  Widget build(BuildContext context) {
    final cartQty = context.watch<CartState>().totalQty;
    final pages = [
      HomeScreen(onOpenCategories: () => setState(() => _tab = 1)),
      const CategoriesScreen(),
      const CartScreen(),
      const WishlistScreen(),
      const AccountScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.nectarine.withValues(alpha: 0.45),
        height: 66,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 2) context.read<CartState>().load().catchError((_) {});
        },
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          const NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'Kategori',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: cartQty > 0,
              label: Text('$cartQty'),
              backgroundColor: AppColors.nectarine,
              textColor: AppColors.onyx,
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: cartQty > 0,
              label: Text('$cartQty'),
              backgroundColor: AppColors.nectarine,
              textColor: AppColors.onyx,
              child: const Icon(Icons.shopping_bag),
            ),
            label: 'Keranjang',
          ),
          const NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(Icons.favorite),
            label: 'Wishlist',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Akun',
          ),
        ],
      ),
    );
  }
}

// Membuka halaman detail produk
void openProduct(BuildContext context, Json p) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: p['id'] as String)));

// Sinkron katalog dari internet ke SQLite, tetap memakai data lokal bila offline
Future<void> _syncCatalog(BuildContext context, {required bool force}) async {
  final sync = CatalogSync(repoOf(context), context.read<AppPreferences>());
  try {
    final added = await sync.sync(force: force);
    if (force && context.mounted) {
      showMessage(context, added == 0 ? 'Katalog sudah terbaru' : '$added produk baru dari internet');
    }
  } on CatalogApiException catch (e) {
    if (force && context.mounted) showMessage(context, '${e.message}. Menampilkan katalog offline.', error: true);
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenCategories});
  final VoidCallback onOpenCategories;

  // Menampilkan beranda pembeli
  @override
  Widget build(BuildContext context) {
    final user = currentUser(context);
    final repo = repoOf(context);
    return Scaffold(
      body: AsyncView<(List<Json>, List<Json>)>(
        load: () async {
          // Unduh katalog dari internet pada pembukaan pertama
          await _syncCatalog(context, force: false);
          return (ShopRepository.categories, await repo.products());
        },
        builder: (context, data, reload) {
          final (cats, products) = data;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  color: AppColors.onyx,
                  padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 16, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Halo, ${user.name.split(' ').first} 👋',
                                  style: const TextStyle(color: Colors.white, fontSize: 15),
                                ),
                                const Text(
                                  'Ayo belanja hari ini!',
                                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const ShopYuLogo(size: 22, color: AppColors.nectarine),
                          const NotificationBell(),
                          // Unduh ulang katalog dari API DummyJSON
                          IconButton(
                            tooltip: 'Perbarui katalog dari internet',
                            icon: const Icon(Icons.cloud_download_outlined, color: Colors.white),
                            onPressed: () async {
                              await _syncCatalog(context, force: true);
                              await reload();
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: () =>
                            Navigator.of(context)
                                .push(MaterialPageRoute(builder: (_) => const ProductListScreen(autofocus: true))),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                          child: const Row(
                            children: [
                              Icon(Icons.search, color: AppColors.muted, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Cari produk, kategori, atau toko...',
                                style: TextStyle(color: AppColors.muted, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: _PromoBanner(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VoucherScreen())),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Kategori', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      ),
                      TextButton(
                        onPressed: onOpenCategories,
                        child: const Text('Lihat Semua', style: TextStyle(color: AppColors.oceanic, fontSize: 12.5)),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 86,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: cats.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (_, i) => _CategoryChip(cats[i]),
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text('Rekomendasi Untukmu', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),
              SliverToBoxAdapter(
                child: ProductGrid(products: products, shrinkWrap: true, onTap: (p) => openProduct(context, p)),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PromoBanner extends StatelessWidget {
  const _PromoBanner({required this.onTap});
  final VoidCallback onTap;

  // Menampilkan banner promo
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      decoration: BoxDecoration(color: AppColors.oceanic, borderRadius: BorderRadius.circular(16)),
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Diskon Hingga', style: TextStyle(color: Colors.white, fontSize: 13)),
                const Text(
                  '50%',
                  style: TextStyle(color: AppColors.nectarine, fontSize: 36, fontWeight: FontWeight.w800, height: 1.1),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.nectarine,
                    foregroundColor: AppColors.onyx,
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  onPressed: onTap,
                  child: const Text('Belanja Sekarang'),
                ),
              ],
            ),
          ),
          const Icon(Icons.shopping_bag, size: 96, color: AppColors.nectarine),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip(this.cat);
  final Json cat;

  // Menampilkan tombol kategori
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => ProductListScreen(category: cat['id'] as String))),
      child: SizedBox(
        width: 68,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(categoryIcon(cat['id']), color: AppColors.onyx),
            ),
            const SizedBox(height: 6),
            Text(cat['name'], style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  // Menampilkan daftar kategori
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kategori')),
      body: AsyncView<List<Json>>(
        load: () async => ShopRepository.categories,
        builder: (context, cats, _) => ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: cats.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) => Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.nectarine.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(categoryIcon(cats[i]['id'])),
              ),
              title: Text(cats[i]['name'], style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => ProductListScreen(category: cats[i]['id'] as String))),
            ),
          ),
        ),
      ),
    );
  }
}
