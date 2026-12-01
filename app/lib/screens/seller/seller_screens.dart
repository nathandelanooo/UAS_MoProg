import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/shop_repository.dart';
import '../../core/format.dart';
import '../../core/image_source.dart';
import '../../core/theme.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../buyer/orders_screens.dart';
import '../common/account_screens.dart';
import '../common/return_screens.dart';

class SellerShell extends StatefulWidget {
  const SellerShell({super.key});
  // Membuat state SellerShell
  @override
  State<SellerShell> createState() => _SellerShellState();
}

class _SellerShellState extends State<SellerShell> {
  int _tab = 0;
  // Dinaikkan agar tab memuat ulang data setelah berpindah
  int _refresh = 0;

  // Pindah tab dan memuat ulang isinya
  void _go(int i) => setState(() {
    _tab = i;
    _refresh++;
  });

  // Menampilkan tab penjual dan navigasi bawah
  @override
  Widget build(BuildContext context) {
    final pages = [
      SellerDashboard(key: ValueKey('d$_refresh'), onNavigate: _go),
      SellerProductsScreen(key: ValueKey('p$_refresh')),
      SellerOrdersScreen(key: ValueKey('o$_refresh')),
      const AccountScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.nectarine.withValues(alpha: 0.45),
        height: 66,
        onDestinationSelected: _go,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Produk',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Pesanan',
          ),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Akun'),
        ],
      ),
    );
  }
}

// Dashboard

class SellerDashboard extends StatelessWidget {
  const SellerDashboard({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;

  // Menampilkan dashboard toko
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return Scaffold(
      body: AsyncView<Json>(
        load: () => repo.sellerDashboard(),
        builder: (context, d, reload) {
          final store = d['store'] as Json;
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                color: AppColors.onyx,
                padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 16, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Toko Saya',
                            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                          ),
                        ),
                        NotificationBell(),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        StoreLogo(url: store['logoUrl'], size: 54),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                store['name'],
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 8,
                                    color: store['active'] == true ? const Color(0xFF5BD48B) : AppColors.danger,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    store['active'] == true ? 'Aktif' : 'Nonaktif',
                                    style: const TextStyle(color: Color(0xFFB9C3C6), fontSize: 12),
                                  ),
                                  const SizedBox(width: 10),
                                  const Icon(Icons.star_rounded, size: 15, color: AppColors.nectarine),
                                  Text(
                                    ' ${store['rating']} (${store['ratingCount']})',
                                    style: const TextStyle(color: Color(0xFFB9C3C6), fontSize: 12),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.9,
                      children: [
                        _Stat(
                          'Pesanan Baru',
                          '${d['newOrders']}',
                          highlight: (d['newOrders'] as int) > 0,
                          onTap: () => onNavigate(2),
                        ),
                        _Stat('Diproses', '${d['processing']}', onTap: () => onNavigate(2)),
                        _Stat('Selesai', '${d['completed']}', onTap: () => onNavigate(2)),
                        _Stat('Produk', '${d['products']}', onTap: () => onNavigate(1)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.payments_outlined, color: AppColors.oceanic),
                        title: const Text(
                          'Pendapatan (pesanan selesai)',
                          style: TextStyle(fontSize: 13, color: AppColors.muted),
                        ),
                        subtitle: Text(
                          rupiah(d['revenue'] as int),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.onyx),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Column(
                        children: [
                          MenuTile(
                            icon: Icons.inventory_2_outlined,
                            label: 'Kelola Produk',
                            onTap: () => onNavigate(1),
                          ),
                          MenuTile(
                            icon: Icons.receipt_long_outlined,
                            label: 'Pesanan Masuk',
                            onTap: () => onNavigate(2),
                          ),
                          MenuTile(
                            icon: Icons.assignment_return_outlined,
                            label: 'Pengajuan Retur',
                            onTap: () async {
                              await Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => const ReturnListScreen(mode: 'seller')));
                              reload();
                            },
                          ),
                          MenuTile(
                            icon: Icons.settings_outlined,
                            label: 'Pengaturan Toko',
                            onTap: () async {
                              await Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => const StoreSettingsScreen()));
                              reload();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.highlight = false, this.onTap});
  final String label;
  final String value;
  final bool highlight;
  final VoidCallback? onTap;

  // Menampilkan kotak statistik
  @override
  Widget build(BuildContext context) => Card(
    color: highlight ? AppColors.nectarine.withValues(alpha: 0.35) : Colors.white,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    ),
  );
}

class StoreLogo extends StatelessWidget {
  const StoreLogo({super.key, this.url, this.size = 54});
  final String? url;
  final double size;

  // Menampilkan logo toko
  @override
  Widget build(BuildContext context) {
    final fallback = Icon(Icons.storefront, color: AppColors.nectarine, size: size * 0.55);
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
      clipBehavior: Clip.antiAlias,
      child: url == null || url!.isEmpty
          ? Container(color: AppColors.oceanic, child: fallback)
          : imageFromSource(
              url!,
              fallback: Container(color: AppColors.oceanic, child: fallback),
            ),
    );
  }
}

// Pengelolaan Produk

class SellerProductsScreen extends StatefulWidget {
  const SellerProductsScreen({super.key});
  // Membuat state SellerProductsScreen
  @override
  State<SellerProductsScreen> createState() => _SellerProductsScreenState();
}

class _SellerProductsScreenState extends State<SellerProductsScreen> {
  final _q = TextEditingController();
  Timer? _debounce;
  Key _key = UniqueKey();
  int? _count;

  // Membersihkan controller dan timer saat layar ditutup
  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  // Memuat ulang daftar produk
  void _reload() => setState(() => _key = UniqueKey());

  // Membuka form tambah atau edit produk
  Future<void> _openForm([Json? product]) async {
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ProductFormScreen(product: product)));
    if (changed == true) _reload();
  }

  // Menampilkan daftar produk toko
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('Produk Saya${_count != null ? ' ($_count)' : ''}'),
        actions: [IconButton(tooltip: 'Tambah produk', icon: const Icon(Icons.add), onPressed: () => _openForm())],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _q,
              decoration: const InputDecoration(hintText: 'Cari produk...', prefixIcon: Icon(Icons.search, size: 20)),
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), _reload);
              },
            ),
          ),
          Expanded(
            child: AsyncView<List<Json>>(
              key: _key,
              load: () async {
                final list = await repo.sellerProducts(q: _q.text.trim());
                if (_q.text.trim().isEmpty) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _count = list.length);
                  });
                }
                return list;
              },
              builder: (context, products, _) => products.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 60),
                        EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'Belum ada produk',
                          subtitle: 'Tambahkan produk pertama untuk mulai berjualan',
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      itemCount: products.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) =>
                          _SellerProductTile(product: products[i], onTap: () => _openForm(products[i])),
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.nectarine,
        foregroundColor: AppColors.onyx,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Produk', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _SellerProductTile extends StatefulWidget {
  const _SellerProductTile({required this.product, required this.onTap});
  final Json product;
  final VoidCallback onTap;
  // Membuat state _SellerProductTile
  @override
  State<_SellerProductTile> createState() => _SellerProductTileState();
}

class _SellerProductTileState extends State<_SellerProductTile> {
  late bool _active = widget.product['active'] == true;

  // Menampilkan satu produk toko
  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final stock = p['stock'] as int;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Opacity(
                opacity: _active ? 1 : 0.45,
                child: ProductImage(url: p['imageUrl'], category: p['category'], size: 60),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p['name'],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                    const SizedBox(height: 2),
                    Text(rupiah(p['price'] as int), style: const TextStyle(fontSize: 13)),
                    Text(
                      'Stok: $stock${stock == 0 ? ' (habis)' : ''} · ${p['sold'] ?? 0} terjual',
                      style: TextStyle(fontSize: 12, color: stock == 0 ? AppColors.danger : AppColors.muted),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _active,
                onChanged: (v) async {
                  setState(() => _active = v);
                  final ok = await runAction(
                    context,
                    () => repoOf(context).updateProduct(p['id'], {'active': v}),
                    success: v ? 'Produk ditampilkan' : 'Produk disembunyikan',
                  );
                  if (!ok && mounted) setState(() => _active = !v);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.product});
  final Json? product;
  // Membuat state ProductFormScreen
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  late final Json _p = widget.product ?? {};
  late final _name = TextEditingController(text: _p['name'] ?? '');
  late final _price = TextEditingController(text: _p['price']?.toString() ?? '');
  late final _stock = TextEditingController(text: _p['stock']?.toString() ?? '');
  late final _desc = TextEditingController(text: _p['description'] ?? '');
  // Foto bisa dari link atau dari file perangkat dalam bentuk data URI
  late String? _fileImage = isDataImage(_p['imageUrl']) ? _p['imageUrl'] as String : null;
  late final _image = TextEditingController(text: _fileImage == null ? (_p['imageUrl'] ?? '') : '');
  late final _colors = TextEditingController(text: ((_p['colors'] as List?) ?? []).join(', '));
  late final _sizes = TextEditingController(text: ((_p['sizes'] as List?) ?? []).join(', '));
  late String _category = _p['category'] ?? 'Pakaian';
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  final List<Json> _categories = ShopRepository.categories;

  // Mengecek apakah sedang mengedit produk
  bool get _editing => widget.product != null;

  // Memilih foto produk dari galeri atau kamera
  Future<void> _pickPhoto() async {
    await runAction(context, () async {
      final data = await showImageSourcePicker(context);
      if (data != null) {
        setState(() {
          _fileImage = data;
          _image.clear();
        });
      }
    });
  }

  // Menghapus foto produk
  void _removePhoto() => setState(() {
    _fileImage = null;
    _image.clear();
  });

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    for (final c in [_name, _price, _stock, _desc, _image, _colors, _sizes]) {
      c.dispose();
    }
    super.dispose();
  }

  // Menyimpan produk
  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final repo = repoOf(context);
    final body = {
      'name': _name.text.trim(),
      'price': int.parse(_price.text),
      'stock': int.parse(_stock.text),
      'category': _category,
      'description': _desc.text.trim(),
      'imageUrl': _fileImage ?? _image.text.trim(),
      'colors': _colors.text,
      'sizes': _sizes.text,
    };
    final ok = await runAction(
      context,
      () => _editing ? repo.updateProduct(_p['id'], body) : repo.createProduct(body),
      success: _editing ? 'Produk diperbarui' : 'Produk ditambahkan',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  // Konfirmasi lalu hapus produk
  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: Text('"${_p['name']}" akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final ok = await runAction(context, () => repoOf(context).deleteProduct(_p['id']), success: 'Produk dihapus');
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  // Menampilkan form produk
  @override
  Widget build(BuildContext context) {
    // Validasi isian angka
    String? number(String? v) => int.tryParse(v ?? '') == null ? 'Masukkan angka' : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit Produk' : 'Tambah Produk'),
        actions: [
          if (_editing)
            IconButton(
              tooltip: 'Hapus',
              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Pratinjau foto, ketuk untuk memilih dari galeri atau file
            ValueListenableBuilder(
              valueListenable: _image,
              builder: (context, value, _) {
                final src = _fileImage ?? value.text.trim();
                return InkWell(
                  key: const Key('photoBox'),
                  onTap: _pickPhoto,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 180,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: src.isEmpty
                        ? const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate_outlined, size: 36, color: AppColors.oceanic),
                              SizedBox(height: 6),
                              Text('Tambah Foto Produk', style: TextStyle(fontWeight: FontWeight.w500)),
                              Text(
                                'Ketuk untuk pilih dari galeri/file (JPG, PNG)',
                                style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                              ),
                            ],
                          )
                        : ProductImage(url: src, category: _category, radius: 0),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: _pickPhoto,
                    icon: const Icon(Icons.photo_library_outlined, size: 20),
                    label: const Text('Pilih Foto'),
                  ),
                ),
                if (_fileImage != null || _image.text.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  TextButton.icon(
                    onPressed: _removePhoto,
                    icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
                    label: const Text('Hapus', style: TextStyle(color: AppColors.danger)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: _fileImage != null
                  ? 'URL Foto (sedang memakai foto dari file)'
                  : 'Atau tempel URL foto (opsional)',
              child: TextFormField(
                controller: _image,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(hintText: 'https://...'),
                // Mengetik link berarti tidak memakai foto dari file lagi
                onChanged: (v) {
                  if (_fileImage != null && v.isNotEmpty) setState(() => _fileImage = null);
                },
              ),
            ),
            LabeledField(
              label: 'Nama Produk',
              child: TextFormField(
                controller: _name,
                decoration: const InputDecoration(hintText: 'cth. Hoodie Polos'),
                validator: (v) => (v ?? '').trim().length < 2 ? 'Nama produk wajib diisi' : null,
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: LabeledField(
                    label: 'Harga (Rp)',
                    child: TextFormField(
                      controller: _price,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(hintText: '350000'),
                      validator: (v) => number(v) ?? (int.parse(v!) < 1 ? 'Harga harus > 0' : null),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: LabeledField(
                    label: 'Stok',
                    child: TextFormField(
                      controller: _stock,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(hintText: '10'),
                      validator: number,
                    ),
                  ),
                ),
              ],
            ),
            LabeledField(
              label: 'Kategori',
              child: DropdownButtonFormField<String>(
                initialValue: _category,
                items: [
                  for (final c in _categories) DropdownMenuItem(value: c['id'] as String, child: Text(c['name'])),
                ],
                onChanged: (v) => setState(() => _category = v!),
              ),
            ),
            LabeledField(
              label: 'Warna (pisahkan dengan koma)',
              child: TextFormField(
                controller: _colors,
                decoration: const InputDecoration(hintText: 'Hitam, Putih'),
              ),
            ),
            LabeledField(
              label: 'Ukuran (pisahkan dengan koma)',
              child: TextFormField(
                controller: _sizes,
                decoration: const InputDecoration(hintText: 'S, M, L, XL'),
              ),
            ),
            LabeledField(
              label: 'Deskripsi',
              child: TextFormField(
                controller: _desc,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(hintText: 'Bahan, ukuran, keunggulan produk...'),
              ),
            ),
            const SizedBox(height: 4),
            CtaButton(label: 'Simpan', loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

// Pesanan Masuk

class SellerOrdersScreen extends StatelessWidget {
  const SellerOrdersScreen({super.key});

  static const tabs = [
    ('new', 'Baru'),
    ('processing', 'Diproses'),
    ('shipped', 'Dikirim'),
    ('completed', 'Selesai'),
    ('cancelled', 'Dibatalkan'),
  ];

  // Menampilkan tab pesanan masuk
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Pesanan Masuk'),
          bottom: TabBar(isScrollable: true, tabs: [for (final t in tabs) Tab(text: t.$2)]),
        ),
        body: TabBarView(children: [for (final t in tabs) _SellerOrderList(status: t.$1)]),
      ),
    );
  }
}

class _SellerOrderList extends StatefulWidget {
  const _SellerOrderList({required this.status});
  final String status;
  // Membuat state _SellerOrderList
  @override
  State<_SellerOrderList> createState() => _SellerOrderListState();
}

class _SellerOrderListState extends State<_SellerOrderList> {
  Key _key = UniqueKey();

  // Menampilkan daftar pesanan per status
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return AsyncView<List<Json>>(
      key: _key,
      load: () => repo.sellerOrders(status: widget.status),
      builder: (context, orders, _) => orders.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 80),
                EmptyState(icon: Icons.inbox_outlined, title: 'Tidak ada pesanan'),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => OrderCard(
                order: orders[i],
                showBuyer: true,
                onTap: () async {
                  await Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => SellerOrderDetailScreen(orderId: orders[i]['id'])));
                  if (mounted) setState(() => _key = UniqueKey());
                },
              ),
            ),
    );
  }
}

class SellerOrderDetailScreen extends StatefulWidget {
  const SellerOrderDetailScreen({super.key, required this.orderId});
  final String orderId;
  // Membuat state SellerOrderDetailScreen
  @override
  State<SellerOrderDetailScreen> createState() => _SellerOrderDetailScreenState();
}

class _SellerOrderDetailScreenState extends State<SellerOrderDetailScreen> {
  Key _key = UniqueKey();
  bool _busy = false;

  static const _next = {
    'new': ('processing', 'Proses Pesanan', 'Pesanan sedang diproses'),
    'processing': ('shipped', 'Kirim Pesanan', 'Pesanan ditandai dikirim'),
    'shipped': ('completed', 'Tandai Selesai', 'Pesanan selesai'),
  };

  // Mengubah status pesanan
  Future<void> _setStatus(String status, String message) async {
    setState(() => _busy = true);
    final ok = await runAction(context, () => repoOf(context).setOrderStatus(widget.orderId, status), success: message);
    if (mounted) {
      setState(() {
        _busy = false;
        if (ok) _key = UniqueKey();
      });
    }
  }

  // Menampilkan detail pesanan toko
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Pesanan')),
      body: AsyncView<Json>(
        key: _key,
        load: () => repo.sellerOrder(widget.orderId),
        builder: (context, o, _) {
          final next = _next[o['status']];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OrderHeader(order: o),
              const SizedBox(height: 12),
              OrderTimeline(status: o['status']),
              const SizedBox(height: 12),
              AddressCard(order: o, title: 'Pembeli & Alamat Pengiriman'),
              const SizedBox(height: 12),
              OrderItemsCard(order: o),
              const SizedBox(height: 12),
              OrderPaymentCard(order: o),
              const SizedBox(height: 20),
              if (next != null)
                CtaButton(label: next.$2, loading: _busy, onPressed: () => _setStatus(next.$1, next.$3)),
              if (o['status'] == 'new') ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                  ),
                  onPressed: _busy ? null : () => _setStatus('cancelled', 'Pesanan ditolak'),
                  child: const Text('Tolak Pesanan'),
                ),
              ],
              OrderReturnSection(orderId: widget.orderId, orderStatus: o['status']),
            ],
          );
        },
      ),
    );
  }
}

// Pengaturan Toko

class StoreSettingsScreen extends StatefulWidget {
  const StoreSettingsScreen({super.key});
  // Membuat state StoreSettingsScreen
  @override
  State<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends State<StoreSettingsScreen> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _logo = TextEditingController();
  bool _active = true;
  bool _accept = true;
  bool _loaded = false;
  bool _busy = false;
  Object? _error;

  // Memuat data toko saat layar dibuka
  @override
  void initState() {
    super.initState();
    _load();
  }

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _logo.dispose();
    super.dispose();
  }

  // Mengambil data toko
  Future<void> _load() async {
    try {
      final s = await repoOf(context).myStore();
      if (!mounted) return;
      setState(() {
        _name.text = s['name'] ?? '';
        _desc.text = s['description'] ?? '';
        _logo.text = s['logoUrl'] ?? '';
        _active = s['active'] == true;
        _accept = s['acceptNewOrders'] == true;
        _loaded = true;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  // Menyimpan pengaturan toko
  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      showMessage(context, 'Nama toko wajib diisi', error: true);
      return;
    }
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => repoOf(context).updateStore(
        name: _name.text.trim(),
        description: _desc.text.trim(),
        logoUrl: _logo.text.trim(),
        active: _active,
        acceptNewOrders: _accept,
      ),
      success: 'Pengaturan toko disimpan',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  // Mengganti logo toko dengan foto dari galeri atau kamera
  Future<void> _editLogo() async {
    await runAction(context, () async {
      final data = await showImageSourcePicker(context);
      if (data != null) setState(() => _logo.text = data);
    });
  }

  // Menampilkan form pengaturan toko
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Toko')),
      body: _error != null
          ? ErrorRetry(error: _error!, onRetry: _load)
          : !_loaded
          ? const Center(child: CircularProgressIndicator(color: AppColors.oceanic))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(child: StoreLogo(url: _logo.text, size: 84)),
                const SizedBox(height: 8),
                Center(
                  child: Text(_name.text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                ),
                Center(
                  child: TextButton(
                    onPressed: _editLogo,
                    child: const Text(
                      'Ubah Logo',
                      style: TextStyle(color: AppColors.oceanic, decoration: TextDecoration.underline),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                LabeledField(
                  label: 'Nama Toko',
                  child: TextField(controller: _name, onChanged: (_) => setState(() {})),
                ),
                LabeledField(
                  label: 'Deskripsi Toko',
                  child: TextField(
                    controller: _desc,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(hintText: 'Ceritakan tentang toko Anda'),
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Status Toko (Aktif)', style: TextStyle(fontSize: 14)),
                        subtitle: const Text(
                          'Nonaktifkan untuk menyembunyikan semua produk',
                          style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                        ),
                        value: _active,
                        onChanged: (v) => setState(() => _active = v),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('Terima Pesanan Baru', style: TextStyle(fontSize: 14)),
                        subtitle: const Text(
                          'Matikan saat toko sedang libur',
                          style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                        ),
                        value: _accept,
                        onChanged: (v) => setState(() => _accept = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                CtaButton(label: 'Simpan Perubahan', loading: _busy, onPressed: _save),
              ],
            ),
    );
  }
}
