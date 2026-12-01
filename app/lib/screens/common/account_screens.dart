import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/shop_repository.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../buyer/buyer_shell.dart';
import '../buyer/orders_screens.dart';
import '../seller/seller_screens.dart';
import 'return_screens.dart';

// Membuka halaman baru
void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  // Konfirmasi lalu logout
  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Anda perlu masuk kembali untuk berbelanja.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      context.read<CartState>().reset();
      context.read<WishlistState>().reset();
      await context.read<AuthState>().logout();
    }
  }

  // Menampilkan halaman akun
  @override
  Widget build(BuildContext context) {
    final user = currentUser(context);
    final seller = user.isSeller;
    final admin = user.isAdmin;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            color: AppColors.onyx,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Akun Saya',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: Colors.white,
                      child: Text(
                        user.initials,
                        style: const TextStyle(color: AppColors.onyx, fontWeight: FontWeight.w700, fontSize: 18),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.name,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
                          ),
                          Text(user.email, style: const TextStyle(color: Color(0xFFB9C3C6), fontSize: 12.5)),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.nectarine,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              admin ? 'Admin' : (seller ? 'Penjual' : 'Pembeli'),
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: Column(
                children: [
                  MenuTile(
                    icon: Icons.person_outline,
                    label: 'Profil & Keamanan',
                    onTap: () => _push(context, const EditProfileScreen()),
                  ),
                  MenuTile(
                    icon: Icons.lock_outline,
                    label: 'Ubah Password',
                    onTap: () => _push(context, const ChangePasswordScreen()),
                  ),
                  if (admin)
                    MenuTile(
                      icon: Icons.notifications_outlined,
                      label: 'Notifikasi',
                      onTap: () => _push(context, const NotificationsScreen()),
                    )
                  else if (!seller) ...[
                    MenuTile(
                      icon: Icons.location_on_outlined,
                      label: 'Alamat Saya',
                      onTap: () => _push(context, const EditProfileScreen(focusAddress: true)),
                    ),
                    MenuTile(
                      icon: Icons.confirmation_number_outlined,
                      label: 'Voucher Saya',
                      onTap: () => _push(context, const VoucherScreen()),
                    ),
                    MenuTile(
                      icon: Icons.favorite_border,
                      label: 'Wishlist',
                      onTap: () => _push(context, const WishlistScreen()),
                    ),
                    MenuTile(
                      icon: Icons.receipt_long_outlined,
                      label: 'Riwayat Pesanan',
                      onTap: () => _push(context, const MyOrdersScreen()),
                    ),
                    MenuTile(
                      icon: Icons.assignment_return_outlined,
                      label: 'Retur Saya',
                      onTap: () => _push(context, const ReturnListScreen(mode: 'buyer')),
                    ),
                    MenuTile(
                      icon: Icons.notifications_outlined,
                      label: 'Notifikasi',
                      onTap: () => _push(context, const NotificationsScreen()),
                    ),
                  ] else
                    MenuTile(
                      icon: Icons.settings_outlined,
                      label: 'Pengaturan Toko',
                      onTap: () => _push(context, const StoreSettingsScreen()),
                    ),
                  MenuTile(
                    icon: Icons.help_outline,
                    label: 'Pusat Bantuan',
                    onTap: () => _push(context, const HelpScreen()),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: Column(
                children: [
                  if (!admin)
                    MenuTile(
                      icon: Icons.swap_horiz,
                      label: seller ? 'Beralih ke Mode Pembeli' : 'Beralih ke Mode Penjual',
                      onTap: () => context.read<AuthState>().switchRole(),
                    ),
                  MenuTile(
                    icon: Icons.logout,
                    label: 'Keluar (Logout)',
                    color: AppColors.danger,
                    onTap: () => _confirmLogout(context),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Center(child: ShopYuLogo(size: 18, color: AppColors.muted)),
          const SizedBox(height: 4),
          const Center(
            child: Text('v1.0.0', style: TextStyle(fontSize: 11, color: AppColors.muted)),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, this.focusAddress = false});
  final bool focusAddress;
  // Membuat state EditProfileScreen
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final User _u = context.read<AuthState>().user!;
  late final _name = TextEditingController(text: _u.name);
  late final _phone = TextEditingController(text: _u.phone);
  late final _address = TextEditingController(text: _u.address);
  // Tanggal lahir dipilih lewat DatePicker dan disimpan ke kolom users.birth_date
  late DateTime? _birthDate = DateTime.tryParse(_u.birthDate ?? '');

  // Membuka kalender untuk memilih tanggal lahir
  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 20),
      firstDate: DateTime(1940),
      lastDate: now,
      helpText: 'Pilih tanggal lahir',
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  final _form = GlobalKey<FormState>();
  bool _busy = false;

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  // Menyimpan perubahan profil
  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => context.read<AuthState>().updateProfile(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        address: _address.text.trim(),
        birthDate: _birthDate == null ? '' : _birthDate!.toIso8601String().substring(0, 10),
      ),
      success: 'Profil disimpan',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  // Menampilkan form edit profil
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.focusAddress ? 'Alamat Saya' : 'Profil & Keamanan')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LabeledField(
              label: 'Email',
              child: TextFormField(initialValue: _u.email, enabled: false),
            ),
            LabeledField(
              label: 'Nama lengkap',
              child: TextFormField(
                controller: _name,
                validator: (v) => (v ?? '').trim().length < 2 ? 'Nama wajib diisi' : null,
              ),
            ),
            LabeledField(
              label: 'Nomor HP',
              child: TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(hintText: '+62 812-xxxx-xxxx'),
              ),
            ),
            LabeledField(
              label: 'Tanggal lahir',
              child: InkWell(
                key: const Key('birthDate'),
                onTap: _pickBirthDate,
                child: InputDecorator(
                  decoration: const InputDecoration(suffixIcon: Icon(Icons.calendar_month_outlined, size: 20)),
                  child: Text(
                    _birthDate == null ? 'Belum diisi' : shortDate(_birthDate!.toIso8601String()),
                    style: TextStyle(color: _birthDate == null ? AppColors.muted : AppColors.onyx),
                  ),
                ),
              ),
            ),
            LabeledField(
              label: 'Alamat pengiriman',
              child: TextFormField(
                controller: _address,
                autofocus: widget.focusAddress,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(hintText: 'Jalan, nomor rumah, kota, kode pos'),
              ),
            ),
            const SizedBox(height: 8),
            CtaButton(label: 'Simpan', loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  // Membuat state ChangePasswordScreen
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  // Menampilkan form ubah password
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ubah Password')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LabeledField(
              label: 'Password lama',
              child: TextFormField(
                controller: _old,
                obscureText: true,
                validator: (v) => (v ?? '').isEmpty ? 'Wajib diisi' : null,
              ),
            ),
            LabeledField(
              label: 'Password baru',
              child: TextFormField(
                controller: _new,
                obscureText: true,
                validator: (v) => (v ?? '').length < 6 ? 'Minimal 6 karakter' : null,
              ),
            ),
            LabeledField(
              label: 'Ulangi password baru',
              child: TextFormField(
                controller: _confirm,
                obscureText: true,
                validator: (v) => v != _new.text ? 'Password tidak sama' : null,
              ),
            ),
            const SizedBox(height: 8),
            CtaButton(
              label: 'Simpan',
              loading: _busy,
              onPressed: () async {
                if (!_form.currentState!.validate()) return;
                setState(() => _busy = true);
                final ok = await runAction(
                  context,
                  () => context.read<AuthState>().changePassword(_old.text, _new.text),
                  success: 'Password berhasil diubah',
                );
                if (!context.mounted) return;
                setState(() => _busy = false);
                if (ok) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class VoucherScreen extends StatelessWidget {
  const VoucherScreen({super.key});

  // Menampilkan daftar voucher
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Voucher Saya')),
      body: AsyncView<List<Json>>(
        load: () => repo.vouchers(),
        builder: (context, vouchers, _) => ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: vouchers.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final v = vouchers[i];
            return Card(
              clipBehavior: Clip.antiAlias,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 84,
                      color: AppColors.oceanic,
                      alignment: Alignment.center,
                      child: Icon(
                        v['type'] == 'shipping' ? Icons.local_shipping_outlined : Icons.sell_outlined,
                        color: AppColors.nectarine,
                        size: 32,
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(v['label'], style: const TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(
                              (v['minSpend'] as int) > 0
                                  ? 'Min. belanja ${rupiah(v['minSpend'] as int)}'
                                  : 'Tanpa minimum belanja',
                              style: const TextStyle(fontSize: 12, color: AppColors.muted),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: AppColors.oceanic),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    v['code'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: AppColors.oceanic,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: v['code']));
                                    showMessage(context, 'Kode ${v['code']} disalin — tempel saat checkout');
                                  },
                                  child: const Text('Salin', style: TextStyle(color: AppColors.oceanic)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  // Menampilkan produk di wishlist
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    // Muat ulang setiap kali daftar wishlist berubah
    final ids = context.watch<WishlistState>().ids;
    return Scaffold(
      appBar: AppBar(title: const Text('Wishlist'), automaticallyImplyLeading: Navigator.of(context).canPop()),
      body: AsyncView<List<Json>>(
        key: ValueKey(Object.hashAllUnordered(ids)),
        load: () => repo.wishlistProducts(),
        builder: (context, products, _) => products.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 80),
                  EmptyState(
                    icon: Icons.favorite_border,
                    title: 'Wishlist kosong',
                    subtitle: 'Ketuk ikon hati pada produk untuk menyimpannya di sini',
                  ),
                ],
              )
            : ProductGrid(products: products, onTap: (p) => openProduct(context, p)),
      ),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faq = [
    (
      'Bagaimana cara melacak pesanan?',
      'Buka Akun → Riwayat Pesanan, lalu pilih pesanan untuk melihat status terbaru.',
    ),
    (
      'Bisakah saya membatalkan pesanan?',
      'Pesanan dapat dibatalkan selama statusnya masih "Baru" (belum diproses penjual).',
    ),
    ('Bagaimana cara memakai voucher?', 'Salin kode dari halaman Voucher Saya, lalu masukkan di halaman Checkout.'),
    ('Bagaimana cara mulai berjualan?', 'Buka Akun → Beralih ke Mode Penjual. Toko Anda akan dibuat otomatis.'),
    ('Kapan pesanan saya dikirim?', 'Penjual biasanya memproses pesanan dalam 1×24 jam setelah pembayaran.'),
  ];

  // Menampilkan pusat bantuan
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pusat Bantuan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                for (final (q, a) in _faq)
                  ExpansionTile(
                    title: Text(q, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                    shape: const Border(),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(a, style: const TextStyle(color: AppColors.muted, height: 1.5))],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionCard(
            title: 'Hubungi Kami',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Email: support@shopyu.id'),
                SizedBox(height: 4),
                Text(
                  'Jam layanan: Senin–Jumat, 09.00–17.00 WIB',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
