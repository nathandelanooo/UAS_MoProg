// Layar retur barang dan notifikasi, dipakai pembeli, penjual, dan admin

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/image_source.dart';
import '../../core/theme.dart';
import '../../data/shop_repository.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';

// Membuka halaman baru dan menunggu sampai halaman itu ditutup
Future<T?> _push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

// Lencana status retur
class ReturnStatusBadge extends StatelessWidget {
  const ReturnStatusBadge(this.status, {super.key});
  final String status;

  // Menampilkan lencana dengan warna sesuai status
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      'requested' => (AppColors.nectarine, AppColors.onyx),
      'escalated' => (const Color(0xFFFFE2BF), const Color(0xFF8A4B00)),
      'approved' || 'shipped' || 'received' => (const Color(0xFFD5ECEF), AppColors.oceanic),
      'refunded' => (const Color(0xFFDDF1E4), AppColors.success),
      _ => (const Color(0xFFF6DADA), AppColors.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        returnStatusLabel[status] ?? status,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

// Bagian retur di detail pesanan: tombol ajukan retur atau status retur yang sudah ada
class OrderReturnSection extends StatefulWidget {
  const OrderReturnSection({super.key, required this.orderId, required this.orderStatus, this.canRequest = false});
  final String orderId;
  final String orderStatus;
  final bool canRequest;

  // Membuat state OrderReturnSection
  @override
  State<OrderReturnSection> createState() => _OrderReturnSectionState();
}

class _OrderReturnSectionState extends State<OrderReturnSection> {
  late Future<Json?> _future = repoOf(context).returnForOrder(widget.orderId);

  // Memuat ulang data retur pesanan
  void _reload() => setState(() => _future = repoOf(context).returnForOrder(widget.orderId));

  // Menampilkan tombol atau kartu status retur
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Json?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SizedBox.shrink();
        final r = snap.data;
        if (r == null) {
          if (!widget.canRequest || widget.orderStatus != 'completed') return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.assignment_return_outlined),
              label: const Text('Ajukan Retur'),
              onPressed: () async {
                final ok = await _push<bool>(context, ReturnRequestScreen(orderId: widget.orderId));
                if (ok == true) _reload();
              },
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Card(
            child: ListTile(
              leading: const Icon(Icons.assignment_return_outlined, color: AppColors.oceanic),
              title: Text('Retur #${r['id']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: Text(r['reason'] as String, style: const TextStyle(fontSize: 12.5)),
              trailing: ReturnStatusBadge(r['status'] as String),
              onTap: () async {
                await _push(context, ReturnDetailScreen(returnId: r['id'] as String));
                _reload();
              },
            ),
          ),
        );
      },
    );
  }
}

// Form pengajuan retur oleh pembeli
class ReturnRequestScreen extends StatefulWidget {
  const ReturnRequestScreen({super.key, required this.orderId});
  final String orderId;

  // Membuat state ReturnRequestScreen
  @override
  State<ReturnRequestScreen> createState() => _ReturnRequestScreenState();
}

class _ReturnRequestScreenState extends State<ReturnRequestScreen> {
  String? _reason;
  final _desc = TextEditingController();
  String? _photo;
  bool _busy = false;

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  // Memilih foto bukti dari kamera atau galeri
  Future<void> _pickPhoto() async {
    final p = await showImageSourcePicker(context);
    if (p != null && mounted) setState(() => _photo = p);
  }

  // Mengirim pengajuan retur ke database
  Future<void> _submit() async {
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () =>
          repoOf(context).requestReturn(widget.orderId, reason: _reason ?? '', description: _desc.text, photo: _photo),
      success: 'Pengajuan retur terkirim ke penjual',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, true);
  }

  // Menampilkan form alasan, deskripsi, dan foto bukti
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan Retur')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Pesanan #${widget.orderId}', style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Alasan retur',
            child: DropdownButtonFormField<String>(
              initialValue: _reason,
              hint: const Text('Pilih alasan'),
              items: [for (final r in ShopRepository.returnReasons) DropdownMenuItem(value: r, child: Text(r))],
              onChanged: (v) => setState(() => _reason = v),
            ),
          ),
          LabeledField(
            label: 'Deskripsi masalah',
            child: TextField(
              controller: _desc,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'Jelaskan kondisi barang (minimal 10 karakter)'),
            ),
          ),
          LabeledField(
            label: 'Foto bukti',
            child: _PhotoPicker(photo: _photo, onPick: _pickPhoto),
          ),
          const SizedBox(height: 8),
          CtaButton(label: 'Kirim Pengajuan', loading: _busy, onPressed: _submit),
        ],
      ),
    );
  }
}

// Kotak pilih foto dengan pratinjau
class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({required this.photo, required this.onPick});
  final String? photo;
  final VoidCallback onPick;

  // Menampilkan pratinjau foto atau tombol pilih foto
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 150,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(12),
          color: Colors.white,
        ),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.center,
        child: photo == null
            ? const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_a_photo_outlined, color: AppColors.oceanic, size: 32),
                  SizedBox(height: 6),
                  Text('Pilih Foto', style: TextStyle(color: AppColors.oceanic)),
                ],
              )
            : SizedBox.expand(child: imageFromSource(photo!, fallback: const Icon(Icons.broken_image_outlined))),
      ),
    );
  }
}

// Daftar retur untuk pembeli, penjual, atau admin
class ReturnListScreen extends StatelessWidget {
  const ReturnListScreen({super.key, required this.mode, this.embedded = false});

  // Nilai mode: buyer, seller, atau admin
  final String mode;
  final bool embedded;

  // Mengambil daftar retur sesuai peran
  Future<List<Json>> _load(ShopRepository repo) => switch (mode) {
    'seller' => repo.sellerReturns(),
    'admin' => repo.adminReturns(),
    _ => repo.myReturns(),
  };

  // Menampilkan daftar retur
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    final body = AsyncView<List<Json>>(
      load: () => _load(repo),
      builder: (context, list, reload) {
        if (list.isEmpty) {
          return ListView(
            children: const [
              SizedBox(height: 80),
              EmptyState(icon: Icons.assignment_return_outlined, title: 'Belum ada pengajuan retur'),
            ],
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final r = list[i];
            final needsAction = switch (mode) {
              'seller' => r['status'] == 'requested' || r['status'] == 'shipped',
              'admin' => r['status'] == 'escalated' || r['status'] == 'received',
              _ => r['status'] == 'approved',
            };
            return Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                leading: needsAction
                    ? const Icon(Icons.error_outline, color: AppColors.danger)
                    : const Icon(Icons.assignment_return_outlined, color: AppColors.oceanic),
                title: Text(
                  'Retur #${r['id']} · ${r['itemName'] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Text(
                  '${mode == 'buyer' ? r['storeName'] : r['buyerName']} · ${r['reason']}\n${dateTime(r['updatedAt'])}',
                  style: const TextStyle(fontSize: 12),
                ),
                isThreeLine: true,
                trailing: ReturnStatusBadge(r['status'] as String),
                onTap: () async {
                  await _push(context, ReturnDetailScreen(returnId: r['id'] as String));
                  reload();
                },
              ),
            );
          },
        );
      },
    );
    if (embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text(mode == 'seller' ? 'Pengajuan Retur' : 'Retur Saya')),
      body: body,
    );
  }
}

// Detail retur beserta tombol aksi sesuai peran
class ReturnDetailScreen extends StatefulWidget {
  const ReturnDetailScreen({super.key, required this.returnId});
  final String returnId;

  // Membuat state ReturnDetailScreen
  @override
  State<ReturnDetailScreen> createState() => _ReturnDetailScreenState();
}

class _ReturnDetailScreenState extends State<ReturnDetailScreen> {
  Key _key = UniqueKey();
  bool _busy = false;
  final _resi = TextEditingController();

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    _resi.dispose();
    super.dispose();
  }

  // Menjalankan aksi retur lalu memuat ulang detail
  Future<void> _act(Future<void> Function() action, String message) async {
    setState(() => _busy = true);
    final ok = await runAction(context, action, success: message);
    if (mounted) {
      setState(() {
        _busy = false;
        if (ok) _key = UniqueKey();
      });
    }
  }

  // Dialog isian alasan, bisa disertai foto bukti
  Future<(String, String?)?> _askReason(String title, {bool withPhoto = false}) {
    final note = TextEditingController();
    String? photo;
    return showDialog<(String, String?)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: note,
                  maxLines: 3,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'Tulis alasan'),
                ),
                if (withPhoto) ...[
                  const SizedBox(height: 12),
                  const Text('Foto bukti (opsional)', style: TextStyle(fontSize: 13)),
                  const SizedBox(height: 6),
                  _PhotoPicker(
                    photo: photo,
                    onPick: () async {
                      final p = await showImageSourcePicker(ctx);
                      if (p != null) setLocal(() => photo = p);
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            TextButton(onPressed: () => Navigator.pop(ctx, (note.text, photo)), child: const Text('Kirim')),
          ],
        ),
      ),
    );
  }

  // Menampilkan detail retur dan aksi yang tersedia
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    final me = context.watch<AuthState>().user!;
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Retur')),
      body: AsyncView<Json>(
        key: _key,
        load: () => repo.returnDetail(widget.returnId),
        builder: (context, r, _) {
          final status = r['status'] as String;
          final isBuyer = r['buyerId'] == me.id;
          final isSeller = r['sellerId'] == me.id;
          final isAdmin = me.isAdmin;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SectionCard(
                title: 'Retur #${r['id']}',
                trailing: ReturnStatusBadge(status),
                child: Column(
                  children: [
                    SummaryRow('Pesanan', '#${r['orderId']}'),
                    SummaryRow('Produk', '${r['itemName'] ?? '-'}'),
                    SummaryRow('Pembeli', '${r['buyerName']}'),
                    SummaryRow('Toko', '${r['storeName']}'),
                    SummaryRow('Diajukan', dateTime(r['createdAt'])),
                    SummaryRow('Total pesanan', rupiah(r['orderTotal'] as int)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _ReturnSteps(status: status),
              const SizedBox(height: 12),
              _Evidence(
                title: 'Bukti dari pembeli',
                heading: r['reason'],
                text: r['description'],
                photo: r['buyerPhoto'],
              ),
              if (r['sellerNote'] != null || r['sellerPhoto'] != null) ...[
                const SizedBox(height: 12),
                _Evidence(title: 'Tanggapan penjual', text: r['sellerNote'], photo: r['sellerPhoto']),
              ],
              if (r['adminNote'] != null) ...[
                const SizedBox(height: 12),
                _Evidence(title: 'Keputusan admin', text: r['adminNote']),
              ],
              if (r['trackingNo'] != null) ...[
                const SizedBox(height: 12),
                SectionCard(title: 'Pengiriman balik', child: SummaryRow('Nomor resi', '${r['trackingNo']}')),
              ],
              if (r['refundAmount'] != null) ...[
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Pengembalian dana',
                  child: SummaryRow('Dana dikembalikan', rupiah(r['refundAmount'] as int), bold: true),
                ),
              ],
              const SizedBox(height: 20),
              ..._actions(repo, r, status, isBuyer: isBuyer, isSeller: isSeller, isAdmin: isAdmin),
            ],
          );
        },
      ),
    );
  }

  // Menyusun tombol aksi berdasarkan status retur dan peran pengguna
  List<Widget> _actions(
    ShopRepository repo,
    Json r,
    String status, {
    required bool isBuyer,
    required bool isSeller,
    required bool isAdmin,
  }) {
    final id = r['id'] as String;
    if (isSeller && status == 'requested') {
      return [
        CtaButton(
          label: 'Setujui Retur',
          loading: _busy,
          onPressed: () => _act(() => repo.sellerDecideReturn(id, approve: true), 'Retur disetujui'),
        ),
        const SizedBox(height: 10),
        _DangerButton(
          label: 'Tolak Retur',
          onPressed: _busy
              ? null
              : () async {
                  final res = await _askReason('Alasan penolakan', withPhoto: true);
                  if (res == null) return;
                  _act(
                    () => repo.sellerDecideReturn(id, approve: false, note: res.$1, photo: res.$2),
                    'Retur ditolak dan diteruskan ke admin',
                  );
                },
        ),
      ];
    }
    if (isAdmin && status == 'escalated') {
      return [
        CtaButton(
          label: 'Setujui Retur',
          loading: _busy,
          onPressed: () async {
            final res = await _askReason('Alasan menyetujui');
            if (res == null) return;
            _act(() => repo.adminDecideReturn(id, approve: true, reason: res.$1), 'Retur disetujui');
          },
        ),
        const SizedBox(height: 10),
        _DangerButton(
          label: 'Tolak Retur',
          onPressed: _busy
              ? null
              : () async {
                  final res = await _askReason('Alasan menolak');
                  if (res == null) return;
                  _act(() => repo.adminDecideReturn(id, approve: false, reason: res.$1), 'Retur ditolak');
                },
        ),
      ];
    }
    if (isBuyer && status == 'approved') {
      return [
        const Text('Kirim barang ke penjual, lalu masukkan nomor resi pengiriman.'),
        const SizedBox(height: 10),
        TextField(
          controller: _resi,
          decoration: const InputDecoration(hintText: 'Nomor resi'),
        ),
        const SizedBox(height: 12),
        CtaButton(
          label: 'Kirim Nomor Resi',
          loading: _busy,
          onPressed: () => _act(() => repo.submitReturnShipping(id, _resi.text), 'Nomor resi tersimpan'),
        ),
      ];
    }
    if (isSeller && status == 'shipped') {
      return [
        CtaButton(
          label: 'Barang Retur Diterima',
          loading: _busy,
          onPressed: () => _act(() => repo.confirmReturnReceived(id), 'Penerimaan barang dikonfirmasi'),
        ),
      ];
    }
    if (isAdmin && status == 'received') {
      return [
        CtaButton(
          label: 'Proses Refund',
          loading: _busy,
          onPressed: () => _act(() => repo.processRefund(id), 'Dana dikembalikan ke pembeli'),
        ),
      ];
    }
    return [];
  }
}

// Tombol merah untuk aksi menolak
class _DangerButton extends StatelessWidget {
  const _DangerButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  // Menampilkan tombol bergaris merah
  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.danger,
      side: const BorderSide(color: AppColors.danger),
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}

// Kartu bukti atau catatan dari satu pihak
class _Evidence extends StatelessWidget {
  const _Evidence({required this.title, this.heading, this.text, this.photo});
  final String title;
  final String? heading;
  final String? text;
  final String? photo;

  // Menampilkan teks dan foto bukti
  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (heading != null) Text(heading!, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (text != null) Text(text!, style: const TextStyle(fontSize: 13.5)),
          if (photo != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: imageFromSource(photo!, fallback: const Icon(Icons.broken_image_outlined)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Urutan tahapan retur
class _ReturnSteps extends StatelessWidget {
  const _ReturnSteps({required this.status});
  final String status;

  static const _steps = ['requested', 'approved', 'shipped', 'received', 'refunded'];

  // Menampilkan tahapan retur yang sudah dan belum dilalui
  @override
  Widget build(BuildContext context) {
    if (status == 'rejected') {
      return const SectionCard(
        child: Row(
          children: [
            Icon(Icons.cancel_outlined, color: AppColors.danger),
            SizedBox(width: 10),
            Expanded(child: Text('Retur ditolak. Pesanan tetap dianggap selesai.')),
          ],
        ),
      );
    }
    final reached = status == 'escalated' ? 0 : _steps.indexOf(status);
    return SectionCard(
      title: 'Tahapan retur',
      child: Column(
        children: [
          for (var i = 0; i < _steps.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    i <= reached ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 18,
                    color: i <= reached ? AppColors.success : AppColors.muted,
                  ),
                  const SizedBox(width: 10),
                  Text(returnStatusLabel[_steps[i]]!, style: const TextStyle(fontSize: 13.5)),
                  if (i == 0 && status == 'escalated') ...[
                    const SizedBox(width: 8),
                    const ReturnStatusBadge('escalated'),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// Ikon lonceng notifikasi dengan jumlah yang belum dibaca
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key, this.color = Colors.white});
  final Color color;

  // Membuat state NotificationBell
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  late Future<int> _count = repoOf(context).unreadNotificationCount();

  // Menampilkan lonceng dan membuka daftar notifikasi
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _count,
      builder: (context, snap) {
        final n = snap.data ?? 0;
        return IconButton(
          tooltip: 'Notifikasi',
          icon: Badge(
            isLabelVisible: n > 0,
            label: Text('$n'),
            child: Icon(Icons.notifications_outlined, color: widget.color),
          ),
          onPressed: () async {
            await _push(context, const NotificationsScreen());
            if (mounted) setState(() => _count = repoOf(context).unreadNotificationCount());
          },
        );
      },
    );
  }
}

// Daftar notifikasi pengguna
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  // Mengambil notifikasi lalu menandainya sudah dibaca
  Future<List<Json>> _load(ShopRepository repo) async {
    final list = await repo.notifications();
    await repo.markNotificationsRead();
    return list;
  }

  // Menampilkan daftar notifikasi
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: AsyncView<List<Json>>(
        load: () => _load(repo),
        builder: (context, list, _) {
          if (list.isEmpty) {
            return ListView(
              children: const [
                SizedBox(height: 80),
                EmptyState(icon: Icons.notifications_none, title: 'Belum ada notifikasi'),
              ],
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: list.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final n = list[i];
              return ListTile(
                tileColor: n['read'] == true ? null : AppColors.nectarine.withValues(alpha: 0.15),
                leading: const Icon(Icons.notifications_outlined, color: AppColors.oceanic),
                title: Text(n['title'] as String, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('${n['body']}\n${dateTime(n['createdAt'])}', style: const TextStyle(fontSize: 12.5)),
                isThreeLine: true,
                onTap: n['returnId'] == null
                    ? null
                    : () => _push(context, ReturnDetailScreen(returnId: n['returnId'] as String)),
              );
            },
          );
        },
      ),
    );
  }
}
