import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/app_preferences.dart';
import '../../data/shop_repository.dart';
import '../../state/app_state.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import 'buyer_shell.dart';
import 'cart_checkout.dart';

// Hasil pencarian atau daftar produk per kategori
class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key, this.category, this.autofocus = false});
  final String? category;
  final bool autofocus;

  // Membuat state ProductListScreen
  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final _q = TextEditingController();
  Timer? _debounce;
  Key _key = UniqueKey();

  // Riwayat pencarian dari SharedPreferences
  List<String> _history = [];

  // Memuat riwayat pencarian saat layar dibuka
  @override
  void initState() {
    super.initState();
    context.read<AppPreferences>().getSearchHistory().then((h) {
      if (mounted) setState(() => _history = h);
    });
  }

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  // Menjalankan pencarian ulang
  void _search() => setState(() => _key = UniqueKey());

  // Menyimpan kata kunci ke riwayat pencarian
  Future<void> _remember() async {
    final h = await context.read<AppPreferences>().addSearchHistory(_q.text);
    if (mounted) setState(() => _history = h);
  }

  // Menampilkan chip riwayat pencarian
  Widget _historyChips() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Pencarian terakhir', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ),
              TextButton(
                onPressed: () async {
                  await context.read<AppPreferences>().clearSearchHistory();
                  setState(() => _history = []);
                },
                child: const Text('Hapus', style: TextStyle(color: AppColors.oceanic, fontSize: 12.5)),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final k in _history)
                ActionChip(
                  avatar: const Icon(Icons.history, size: 16),
                  label: Text(k, style: const TextStyle(fontSize: 12.5)),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.border),
                  onPressed: () {
                    _q.text = k;
                    _search();
                    _remember();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  // Menampilkan pencarian dan daftar produk
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    final showHistory = _q.text.trim().isEmpty && _history.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _q,
            autofocus: widget.autofocus,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: widget.category == null ? 'Cari produk...' : 'Cari di ${widget.category}',
              prefixIcon: const Icon(Icons.search, size: 20),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
            // Cari otomatis 350 ms setelah berhenti mengetik
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), _search);
            },
            onSubmitted: (_) {
              _search();
              _remember();
            },
          ),
        ),
      ),
      body: Column(
        children: [
          if (showHistory) _historyChips(),
          Expanded(
            child: AsyncView<List<Json>>(
              key: _key,
              load: () => repo.products(q: _q.text.trim(), category: widget.category),
              builder: (context, products, _) => products.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 80),
                        EmptyState(
                          icon: Icons.search_off,
                          title: 'Produk tidak ditemukan',
                          subtitle: 'Coba kata kunci lain',
                        ),
                      ],
                    )
                  : ProductGrid(
                      products: products,
                      onTap: (p) {
                        _remember();
                        openProduct(context, p);
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.productId});
  final String productId;

  // Membuat state ProductDetailScreen
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  String? _color;
  String? _size;
  int _qty = 1;
  bool _busy = false;

  static const _swatches = {
    'Hitam': Color(0xFF111111),
    'Abu-abu': Color(0xFF8D8D8D),
    'Krem': Color(0xFFF3E6CF),
    'Putih': Color(0xFFFFFFFF),
    'Biru': Color(0xFF2F5D8C),
    'Hijau': Color(0xFF3C6E47),
  };

  // Menambah produk ke keranjang
  Future<bool> _addToCart(Json p) async {
    final colors = (p['colors'] as List).cast<String>();
    final sizes = (p['sizes'] as List).cast<String>();
    if (colors.isNotEmpty && _color == null) {
      showMessage(context, 'Pilih warna terlebih dahulu', error: true);
      return false;
    }
    if (sizes.isNotEmpty && _size == null) {
      showMessage(context, 'Pilih ukuran terlebih dahulu', error: true);
      return false;
    }
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => context.read<CartState>().add(p['id'], qty: _qty, size: _size, color: _color),
    );
    if (mounted) setState(() => _busy = false);
    return ok;
  }

  // Menampilkan detail produk
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    final wish = context.watch<WishlistState>();
    return AsyncView<Json>(
      load: () => repo.product(widget.productId),
      builder: (context, p, _) {
        final colors = (p['colors'] as List).cast<String>();
        final sizes = (p['sizes'] as List).cast<String>();
        final stock = p['stock'] as int;
        _color ??= colors.length == 1 ? colors.first : null;
        _size ??= sizes.length == 1 ? sizes.first : null;
        return Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(
                icon: Icon(
                  wish.contains(p['id']) ? Icons.favorite : Icons.favorite_border,
                  color: wish.contains(p['id']) ? AppColors.danger : null,
                ),
                onPressed: () => runAction(context, () => wish.toggle(p['id'])),
              ),
              IconButton(
                icon: const Icon(Icons.share_outlined),
                onPressed: () => showMessage(context, 'Tautan produk disalin: shopyu.id/p/${p['id']}'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              AspectRatio(
                aspectRatio: 1.2,
                child: ProductImage(url: p['imageUrl'], category: p['category'], radius: 0, iconSize: 120),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p['name'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded, size: 18, color: AppColors.nectarine),
                        Text(
                          ' ${p['rating']} (${p['reviewCount']} ulasan) · ${p['sold'] ?? 0} terjual',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 12,
                          backgroundColor: AppColors.onyx,
                          child: Icon(Icons.storefront, size: 14, color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        // Flexible agar nama toko yang panjang dipotong dan tidak overflow
                        Flexible(
                          child: Text(
                            p['storeName'],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.verified, size: 14, color: AppColors.oceanic),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(rupiah(p['price'] as int), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    Text(
                      stock > 0 ? 'Stok: $stock' : 'Stok habis',
                      style: TextStyle(fontSize: 12, color: stock > 0 ? AppColors.muted : AppColors.danger),
                    ),
                    if (colors.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(
                        'Warna${_color != null ? ': $_color' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        children: [
                          for (final c in colors)
                            Tooltip(
                              message: c,
                              child: GestureDetector(
                                onTap: () => setState(() => _color = c),
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _color == c ? AppColors.oceanic : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  child: CircleAvatar(
                                    radius: 14,
                                    backgroundColor: AppColors.border,
                                    child: CircleAvatar(
                                      radius: 13,
                                      backgroundColor: _swatches[c] ?? AppColors.nectarine,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (sizes.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text('Ukuran', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in sizes)
                            ChoiceChip(
                              label: Text(s),
                              selected: _size == s,
                              showCheckmark: false,
                              selectedColor: AppColors.onyx,
                              backgroundColor: Colors.white,
                              labelStyle: TextStyle(
                                color: _size == s ? Colors.white : AppColors.onyx,
                                fontWeight: FontWeight.w600,
                              ),
                              side: const BorderSide(color: AppColors.border),
                              onSelected: (_) => setState(() => _size = s),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Text('Jumlah', style: TextStyle(fontWeight: FontWeight.w600)),
                        const Spacer(),
                        QtyStepper(
                          qty: _qty,
                          onChanged: (v) => setState(() => _qty = v.clamp(1, stock < 1 ? 1 : stock)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Text('Deskripsi', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text(p['description'] ?? '', style: const TextStyle(height: 1.5, color: Color(0xFF3B4448))),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: OutlinedButton(
                      key: const Key('addToCart'),
                      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: stock < 1 || _busy
                          ? null
                          : () async {
                              if (await _addToCart(p) && context.mounted) {
                                showMessage(context, 'Ditambahkan ke keranjang');
                              }
                            },
                      child: const Icon(Icons.add_shopping_cart),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CtaButton(
                      label: stock < 1 ? 'Stok Habis' : 'Beli Sekarang',
                      loading: _busy,
                      onPressed: stock < 1
                          ? null
                          : () async {
                              if (await _addToCart(p) && context.mounted) {
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen()));
                              }
                            },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.qty, required this.onChanged});
  final int qty;
  final ValueChanged<int> onChanged;

  // Menampilkan tombol tambah dan kurang jumlah
  @override
  Widget build(BuildContext context) {
    // Membuat tombol ikon kecil
    Widget btn(IconData icon, VoidCallback? onTap) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Icon(icon, size: 16, color: onTap == null ? AppColors.border : AppColors.onyx),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
        color: Colors.white,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove, qty > 1 ? () => onChanged(qty - 1) : null),
          SizedBox(
            width: 30,
            child: Text(
              '$qty',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          btn(Icons.add, () => onChanged(qty + 1)),
        ],
      ),
    );
  }
}
