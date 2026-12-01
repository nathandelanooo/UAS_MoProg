import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/shop_repository.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../common/account_screens.dart';
import 'orders_screens.dart';
import 'product_screens.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  // Menampilkan isi keranjang
  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: canPop,
        title: Text('Keranjang (${cart.totalQty})'),
        actions: [
          if (cart.items.isNotEmpty)
            TextButton(
              onPressed: () => runAction(context, () => cart.selectAll(!cart.allSelected)),
              child: Text(
                cart.allSelected ? 'Batal Pilih' : 'Pilih Semua',
                style: const TextStyle(color: AppColors.oceanic),
              ),
            ),
        ],
      ),
      body: cart.loading && cart.items.isEmpty
          ? const Center(child: CircularProgressIndicator(color: AppColors.oceanic))
          : cart.items.isEmpty
          ? const EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Keranjang masih kosong',
              subtitle: 'Yuk, temukan produk favoritmu di beranda',
            )
          : RefreshIndicator(
              onRefresh: cart.load,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: cart.items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _CartItemTile(cart.items[i]),
              ),
            ),
      bottomNavigationBar: cart.items.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VoucherScreen())),
                      child: const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Icon(Icons.confirmation_number_outlined, size: 18, color: AppColors.oceanic),
                            SizedBox(width: 8),
                            Text('Voucher', style: TextStyle(fontSize: 13)),
                            Spacer(),
                            Text('Pilih Voucher', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                            Icon(Icons.chevron_right, size: 18, color: AppColors.muted),
                          ],
                        ),
                      ),
                    ),
                    SummaryRow('Subtotal (${cart.selectedCount} produk)', rupiah(cart.subtotal), bold: true),
                    const SizedBox(height: 10),
                    CtaButton(
                      label: 'Checkout',
                      onPressed: cart.selectedCount == 0
                          ? null
                          : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _CartItemTile extends StatelessWidget {
  const _CartItemTile(this.item);
  final Json item;

  // Menampilkan satu item keranjang
  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartState>();
    final p = item['product'] as Json;
    final id = item['id'] as String;
    final variant = [item['color'], item['size']].whereType<String>().join(', ');
    return Dismissible(
      key: ValueKey(id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) => runAction(context, () => cart.remove(id)),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Checkbox(
                value: item['selected'] == true,
                activeColor: AppColors.oceanic,
                onChanged: (v) => runAction(context, () => cart.toggle(id, v ?? false)),
              ),
              ProductImage(url: p['imageUrl'], category: p['category'], size: 72),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p['name'],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    if (variant.isNotEmpty) Text(variant, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    const SizedBox(height: 4),
                    Text(
                      rupiah(p['price'] as int),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        QtyStepper(
                          qty: item['qty'] as int,
                          onChanged: (v) => runAction(context, () => cart.setQty(id, v)),
                        ),
                        const Spacer(),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Hapus',
                          icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
                          onPressed: () => runAction(context, () => cart.remove(id)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  // Membuat state CheckoutScreen
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  List<Json> _shipping = [];
  List<Json> _payments = [];
  String _ship = 'regular';
  String _pay = 'bank';
  final _voucher = TextEditingController();
  Json? _appliedVoucher;
  bool _busy = false;
  Object? _error;

  // Memuat data checkout saat layar dibuka
  @override
  void initState() {
    super.initState();
    _load();
  }

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    _voucher.dispose();
    super.dispose();
  }

  // Mengambil keranjang, alamat, dan pilihan pengiriman
  Future<void> _load() async {
    try {
      await context.read<CartState>().load();
      if (!mounted) return;
      setState(() {
        _shipping = ShopRepository.shippingMethods;
        _payments = ShopRepository.paymentMethods;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  // Ongkos kirim dari metode pengiriman terpilih
  int get _fee => (_shipping.where((s) => s['id'] == _ship).firstOrNull?['fee'] as int?) ?? 0;

  // Memakai kode voucher
  Future<void> _applyVoucher(int subtotal) async {
    final code = _voucher.text.trim();
    if (code.isEmpty) return;
    await runAction(context, () async {
      final v = await repoOf(context).validateVoucher(code, subtotal, _fee);
      setState(() => _appliedVoucher = v);
    }, success: 'Voucher berhasil dipakai');
  }

  // Membuat pesanan dari keranjang
  Future<void> _placeOrder(Json user) async {
    if (user['address'].toString().trim().isEmpty) {
      showMessage(context, 'Isi alamat pengiriman terlebih dahulu', error: true);
      return;
    }
    setState(() => _busy = true);
    final repo = repoOf(context);
    final cart = context.read<CartState>();
    final nav = Navigator.of(context);
    await runAction(context, () async {
      final orders = await repo.createOrder(
        shippingMethod: _ship,
        paymentMethod: _pay,
        voucherCode: _appliedVoucher?['code'] as String?,
      );
      await cart.load();
      nav.pushReplacement(MaterialPageRoute(builder: (_) => OrderSuccessScreen(orders: orders)));
    });
    if (mounted) setState(() => _busy = false);
  }

  // Menampilkan halaman checkout
  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final user = context.watch<AuthState>().user!;
    final selected = cart.items.where((i) => i['selected'] == true).toList();
    // Potongan voucher bergantung pada ongkir, jadi dihitung ulang untuk tampilan
    final discount = _appliedVoucher == null
        ? 0
        : (_appliedVoucher!['type'] == 'shipping'
              ? _fee.clamp(0, _appliedVoucher!['maxDiscount'] as int)
              : _appliedVoucher!['discount'] as int);
    final total = cart.subtotal + _fee - discount;

    Widget body;
    if (_error != null) {
      body = ErrorRetry(error: _error!, onRetry: _load);
    } else if (_shipping.isEmpty) {
      body = const Center(child: CircularProgressIndicator(color: AppColors.oceanic));
    } else {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _Steps(current: 1),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Alamat Pengiriman',
            trailing: GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen())),
              child: const Text(
                'Ubah',
                style: TextStyle(color: AppColors.oceanic, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (user.phone.isNotEmpty) _iconLine(Icons.phone_outlined, user.phone),
                _iconLine(
                  Icons.location_on_outlined,
                  user.address.isEmpty ? 'Belum ada alamat — ketuk Ubah' : user.address,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Produk Dipesan',
            child: Column(
              children: [
                for (final it in selected)
                  OrderItemRow({...it['product'] as Json, 'qty': it['qty'], 'size': it['size'], 'color': it['color']}),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Metode Pengiriman',
            padding: const EdgeInsets.fromLTRB(4, 14, 14, 6),
            child: RadioGroup<String>(
              groupValue: _ship,
              onChanged: (v) => setState(() => _ship = v!),
              child: Column(
                children: [
                  for (final s in _shipping)
                    RadioListTile<String>(
                      value: s['id'],
                      dense: true,
                      activeColor: AppColors.oceanic,
                      title: Text(s['label'], style: const TextStyle(fontSize: 13.5)),
                      secondary: Text(rupiah(s['fee'] as int), style: const TextStyle(fontSize: 13)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Metode Pembayaran',
            child: Column(
              children: [
                for (final p in _payments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _PayOption(p, selected: _pay == p['id'], onTap: () => setState(() => _pay = p['id'])),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Voucher',
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _voucher,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      hintText: 'Kode voucher (cth. SHOPYU50)',
                      suffixIcon: _appliedVoucher == null
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => setState(() {
                                _appliedVoucher = null;
                                _voucher.clear();
                              }),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 92,
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                    onPressed: () => _applyVoucher(cart.subtotal),
                    child: const Text('Pakai'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Ringkasan',
            child: Column(
              children: [
                SummaryRow('Subtotal (${cart.selectedCount} produk)', rupiah(cart.subtotal)),
                SummaryRow('Ongkos kirim', rupiah(_fee)),
                if (discount > 0) SummaryRow('Diskon voucher', '-${rupiah(discount)}', valueColor: AppColors.success),
                const Divider(height: 16),
                SummaryRow('Total Pembayaran', rupiah(total), bold: true),
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: body,
      bottomNavigationBar: _shipping.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Total', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                          Text(rupiah(total), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: CtaButton(
                        label: 'Bayar Sekarang',
                        loading: _busy,
                        onPressed: selected.isEmpty ? null : () => _placeOrder(user.json),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  // Membuat baris ikon dan teks
  Widget _iconLine(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: AppColors.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
        ),
      ],
    ),
  );
}

class _PayOption extends StatelessWidget {
  const _PayOption(this.p, {required this.selected, required this.onTap});
  final Json p;
  final bool selected;
  final VoidCallback onTap;

  // Menampilkan satu pilihan metode pembayaran
  @override
  Widget build(BuildContext context) {
    final icon = switch (p['id']) {
      'bank' => Icons.account_balance_outlined,
      'ewallet' => Icons.account_balance_wallet_outlined,
      'card' => Icons.credit_card,
      _ => Icons.payments_outlined,
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? AppColors.oceanic : AppColors.border, width: selected ? 1.6 : 1),
          color: selected ? AppColors.oceanic.withValues(alpha: 0.04) : null,
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: AppColors.oceanic),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p['label'], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  Text(p['detail'], style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? AppColors.oceanic : AppColors.border,
            ),
          ],
        ),
      ),
    );
  }
}

// Penunjuk langkah checkout: alamat, pembayaran, selesai
class _Steps extends StatelessWidget {
  const _Steps({required this.current});
  final int current;

  // Menampilkan langkah checkout
  @override
  Widget build(BuildContext context) {
    const labels = ['Alamat', 'Pembayaran', 'Selesai'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          Column(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: i <= current ? AppColors.oceanic : Colors.white,
                child: i < current
                    ? const Icon(Icons.check, size: 15, color: Colors.white)
                    : Text(
                        '${i + 1}',
                        style: TextStyle(fontSize: 12, color: i <= current ? Colors.white : AppColors.muted),
                      ),
              ),
              const SizedBox(height: 4),
              Text(labels[i], style: TextStyle(fontSize: 11, color: i <= current ? AppColors.onyx : AppColors.muted)),
            ],
          ),
          if (i < labels.length - 1)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 16),
                color: i < current ? AppColors.oceanic : AppColors.border,
              ),
            ),
        ],
      ],
    );
  }
}

class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({super.key, required this.orders});
  final List<Json> orders;

  // Menampilkan halaman pesanan berhasil
  @override
  Widget build(BuildContext context) {
    final total = orders.fold<int>(0, (s, o) => s + (o['total'] as int));
    final pay = orders.first['paymentMethod'];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Steps(current: 2),
                  const SizedBox(height: 40),
                  const Icon(Icons.check_circle, size: 88, color: AppColors.success),
                  const SizedBox(height: 16),
                  const Text(
                    'Pesanan Berhasil Dibuat!',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    pay == 'cod'
                        ? 'Siapkan ${rupiah(total)} saat kurir tiba.'
                        : 'Pembayaran ${rupiah(total)} diterima. Penjual akan segera memproses pesananmu.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    orders.map((o) => '#${o['id']}').join(', '),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 32),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => orders.length == 1
                            ? BuyerOrderDetailScreen(orderId: orders.first['id'])
                            : const MyOrdersScreen(),
                      ),
                    ),
                    child: const Text('Lihat Pesanan'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                    child: const Text('Kembali Belanja'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
