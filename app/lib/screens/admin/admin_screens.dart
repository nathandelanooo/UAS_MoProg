// Layar admin: keputusan retur, kelola voucher, dan kelola pengguna

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/shop_repository.dart';
import '../../widgets/common.dart';
import '../common/account_screens.dart';
import '../common/return_screens.dart';

// Kerangka utama admin dengan empat tab
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  // Membuat state AdminShell
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tab = 0;
  int _refresh = 0;

  // Pindah tab dan memuat ulang isinya
  void _go(int i) => setState(() {
    _tab = i;
    _refresh++;
  });

  // Menampilkan tab admin dan navigasi bawah
  @override
  Widget build(BuildContext context) {
    final pages = [
      AdminReturnsScreen(key: ValueKey('r$_refresh')),
      AdminVouchersScreen(key: ValueKey('v$_refresh')),
      AdminUsersScreen(key: ValueKey('u$_refresh')),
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
          NavigationDestination(
            icon: Icon(Icons.assignment_return_outlined),
            selectedIcon: Icon(Icons.assignment_return),
            label: 'Retur',
          ),
          NavigationDestination(
            icon: Icon(Icons.confirmation_number_outlined),
            selectedIcon: Icon(Icons.confirmation_number),
            label: 'Voucher',
          ),
          NavigationDestination(icon: Icon(Icons.group_outlined), selectedIcon: Icon(Icons.group), label: 'Pengguna'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Akun'),
        ],
      ),
    );
  }
}

// AppBar yang dipakai di semua tab admin
PreferredSizeWidget _adminBar(String title, {List<Widget> actions = const []}) => AppBar(
  automaticallyImplyLeading: false,
  title: Text(title),
  actions: [
    ...actions,
    const NotificationBell(color: AppColors.onyx),
  ],
);

// Tab daftar semua retur
class AdminReturnsScreen extends StatelessWidget {
  const AdminReturnsScreen({super.key});

  // Menampilkan daftar retur untuk admin
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: _adminBar('Pengajuan Retur'),
    body: const ReturnListScreen(mode: 'admin', embedded: true),
  );
}

// Tab kelola voucher
class AdminVouchersScreen extends StatefulWidget {
  const AdminVouchersScreen({super.key});
  // Membuat state AdminVouchersScreen
  @override
  State<AdminVouchersScreen> createState() => _AdminVouchersScreenState();
}

class _AdminVouchersScreenState extends State<AdminVouchersScreen> {
  Key _key = UniqueKey();

  // Memuat ulang daftar voucher
  void _reload() => setState(() => _key = UniqueKey());

  // Konfirmasi lalu hapus voucher
  Future<void> _delete(String code) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus voucher $code?'),
        content: const Text('Voucher tidak bisa dipakai lagi oleh pembeli.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (await runAction(context, () => repoOf(context).deleteVoucher(code), success: 'Voucher dihapus')) _reload();
  }

  // Menampilkan daftar voucher beserta saklar aktif
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return Scaffold(
      appBar: _adminBar('Kelola Voucher'),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.nectarine,
        foregroundColor: AppColors.onyx,
        icon: const Icon(Icons.add),
        label: const Text('Buat Voucher'),
        onPressed: () async {
          final ok = await Navigator.of(context)
              .push<bool>(MaterialPageRoute(builder: (_) => const VoucherFormScreen()));
          if (ok == true) _reload();
        },
      ),
      body: AsyncView<List<Json>>(
        key: _key,
        load: () => repo.vouchers(includeInactive: true),
        builder: (context, list, reload) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final v = list[i];
            final code = v['code'] as String;
            return Card(
              child: ListTile(
                leading: const Icon(Icons.confirmation_number_outlined, color: AppColors.oceanic),
                title: Text(code, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  '${v['label']}\nMin. belanja ${rupiah(v['minSpend'] as int)}',
                  style: const TextStyle(fontSize: 12.5),
                ),
                isThreeLine: true,
                onLongPress: () => _delete(code),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: v['active'] == true,
                      onChanged: (on) async {
                        if (await runAction(context, () => repo.setVoucherActive(code, on))) reload();
                      },
                    ),
                    IconButton(
                      tooltip: 'Hapus',
                      icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                      onPressed: () => _delete(code),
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

// Form pembuatan voucher baru
class VoucherFormScreen extends StatefulWidget {
  const VoucherFormScreen({super.key});
  // Membuat state VoucherFormScreen
  @override
  State<VoucherFormScreen> createState() => _VoucherFormScreenState();
}

class _VoucherFormScreenState extends State<VoucherFormScreen> {
  final _code = TextEditingController();
  final _value = TextEditingController();
  final _max = TextEditingController();
  final _min = TextEditingController(text: '0');
  final _label = TextEditingController();
  String _type = 'percent';
  bool _busy = false;

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    for (final c in [_code, _value, _max, _min, _label]) {
      c.dispose();
    }
    super.dispose();
  }

  // Menyimpan voucher baru ke database
  Future<void> _save() async {
    setState(() => _busy = true);
    final value = int.tryParse(_value.text) ?? 0;
    final ok = await runAction(
      context,
      () => repoOf(context).createVoucher(
        code: _code.text,
        type: _type,
        value: value,
        maxDiscount: _type == 'fixed' ? value : int.tryParse(_max.text) ?? 0,
        minSpend: int.tryParse(_min.text) ?? -1,
        label: _label.text,
      ),
      success: 'Voucher dibuat',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, true);
  }

  // Menampilkan form isian voucher
  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Scaffold(
      appBar: AppBar(title: const Text('Buat Voucher')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LabeledField(
            label: 'Kode voucher',
            child: TextField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(hintText: 'Contoh: UASHEMAT'),
            ),
          ),
          LabeledField(
            label: 'Jenis voucher',
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'percent', label: Text('Persen')),
                ButtonSegment(value: 'fixed', label: Text('Potongan')),
                ButtonSegment(value: 'shipping', label: Text('Ongkir')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
          ),
          LabeledField(
            label: _type == 'percent' ? 'Persentase diskon (%)' : 'Nilai potongan (Rp)',
            child: TextField(controller: _value, keyboardType: TextInputType.number, inputFormatters: digits),
          ),
          if (_type != 'fixed')
            LabeledField(
              label: 'Maksimal potongan (Rp)',
              child: TextField(controller: _max, keyboardType: TextInputType.number, inputFormatters: digits),
            ),
          LabeledField(
            label: 'Minimal belanja (Rp)',
            child: TextField(controller: _min, keyboardType: TextInputType.number, inputFormatters: digits),
          ),
          LabeledField(
            label: 'Keterangan (opsional)',
            child: TextField(
              controller: _label,
              decoration: const InputDecoration(hintText: 'Kosongkan untuk dibuat otomatis'),
            ),
          ),
          const SizedBox(height: 8),
          CtaButton(label: 'Simpan Voucher', loading: _busy, onPressed: _save),
        ],
      ),
    );
  }
}

// Tab kelola pengguna (blokir dan buka blokir)
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});
  // Membuat state AdminUsersScreen
  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  String _q = '';
  Key _key = UniqueKey();

  // Konfirmasi lalu ubah status blokir pengguna
  Future<void> _toggleBan(Json u) async {
    final ban = u['banned'] != true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ban ? 'Blokir ${u['name']}?' : 'Buka blokir ${u['name']}?'),
        content: Text(
          ban
              ? 'Pengguna tidak bisa login dan produk tokonya disembunyikan dari pembeli.'
              : 'Pengguna bisa login kembali dan produknya tampil lagi.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ban ? 'Blokir' : 'Buka Blokir', style: TextStyle(color: ban ? AppColors.danger : null)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done = await runAction(
      context,
      () => repoOf(context).setUserBanned(u['id'] as String, ban),
      success: ban ? 'Pengguna diblokir' : 'Blokir dibuka',
    );
    if (done) setState(() => _key = UniqueKey());
  }

  // Menampilkan pencarian dan daftar pengguna
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return Scaffold(
      appBar: _adminBar('Kelola Pengguna'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari nama atau email'),
              onSubmitted: (v) => setState(() {
                _q = v;
                _key = UniqueKey();
              }),
            ),
          ),
          Expanded(
            child: AsyncView<List<Json>>(
              key: _key,
              load: () => repo.adminUsers(q: _q),
              builder: (context, list, _) => ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final u = list[i];
                  final banned = u['banned'] == true;
                  final admin = u['isAdmin'] == true;
                  final role = admin ? 'Admin' : (u['storeName'] != null ? 'Penjual · ${u['storeName']}' : 'Pembeli');
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: banned ? AppColors.danger : AppColors.oceanic,
                        foregroundColor: Colors.white,
                        child: Icon(banned ? Icons.block : Icons.person_outline),
                      ),
                      title: Text('${u['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${u['email']}\n$role${banned ? ' · Diblokir' : ''}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      isThreeLine: true,
                      trailing: admin
                          ? null
                          : TextButton(
                              onPressed: () => _toggleBan(u),
                              child: Text(
                                banned ? 'Buka Blokir' : 'Blokir',
                                style: TextStyle(color: banned ? AppColors.oceanic : AppColors.danger),
                              ),
                            ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
