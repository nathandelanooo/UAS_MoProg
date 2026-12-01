import 'package:material_ui/material_ui.dart';

import '../../data/shop_repository.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../common/return_screens.dart';

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  static const tabs = [
    ('', 'Semua'),
    ('new', 'Baru'),
    ('processing', 'Diproses'),
    ('shipped', 'Dikirim'),
    ('completed', 'Selesai'),
    ('cancelled', 'Dibatalkan'),
  ];

  // Membuat state MyOrdersScreen
  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  // Filter tanggal dari Date Range Picker, null berarti semua tanggal
  DateTimeRange? _range;

  // Memilih rentang tanggal filter pesanan
  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _range,
      helpText: 'Filter tanggal pesanan',
      saveText: 'Terapkan',
    );
    if (picked != null) setState(() => _range = picked);
  }

  // Menampilkan tab status pesanan
  @override
  Widget build(BuildContext context) {
    final range = _range;
    return DefaultTabController(
      length: MyOrdersScreen.tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Pesanan Saya'),
          actions: [
            IconButton(tooltip: 'Filter tanggal', icon: const Icon(Icons.date_range_outlined), onPressed: _pickRange),
          ],
          bottom: TabBar(isScrollable: true, tabs: [for (final t in MyOrdersScreen.tabs) Tab(text: t.$2)]),
        ),
        body: Column(
          children: [
            if (range != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    avatar: const Icon(Icons.event, size: 16),
                    label: Text(
                      '${shortDate(range.start.toIso8601String())} – ${shortDate(range.end.toIso8601String())}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    onPressed: _pickRange,
                    onDeleted: () => setState(() => _range = null),
                  ),
                ),
              ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final t in MyOrdersScreen.tabs)
                    _OrderList(key: ValueKey('${t.$1}|${range?.start}|${range?.end}'), status: t.$1, range: range),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderList extends StatefulWidget {
  const _OrderList({super.key, required this.status, this.range});
  final String status;
  final DateTimeRange? range;
  // Membuat state _OrderList
  @override
  State<_OrderList> createState() => _OrderListState();
}

class _OrderListState extends State<_OrderList> {
  Key _key = UniqueKey();

  // Menampilkan daftar pesanan per status
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return AsyncView<List<Json>>(
      key: _key,
      load: () => repo.myOrders(status: widget.status, from: widget.range?.start, to: widget.range?.end),
      builder: (context, orders, _) => orders.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 80),
                EmptyState(icon: Icons.receipt_long_outlined, title: 'Belum ada pesanan'),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => OrderCard(
                order: orders[i],
                onTap: () async {
                  await Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => BuyerOrderDetailScreen(orderId: orders[i]['id'])));
                  if (mounted) setState(() => _key = UniqueKey());
                },
              ),
            ),
    );
  }
}

class BuyerOrderDetailScreen extends StatefulWidget {
  const BuyerOrderDetailScreen({super.key, required this.orderId});
  final String orderId;
  // Membuat state BuyerOrderDetailScreen
  @override
  State<BuyerOrderDetailScreen> createState() => _BuyerOrderDetailScreenState();
}

class _BuyerOrderDetailScreenState extends State<BuyerOrderDetailScreen> {
  Key _key = UniqueKey();
  bool _busy = false;

  // Membatalkan atau menyelesaikan pesanan
  Future<void> _act(String action, String message) async {
    setState(() => _busy = true);
    final repo = repoOf(context);
    final ok = await runAction(
      context,
      () => action == 'cancel' ? repo.cancelMyOrder(widget.orderId) : repo.completeMyOrder(widget.orderId),
      success: message,
    );
    if (mounted) {
      setState(() {
        _busy = false;
        if (ok) _key = UniqueKey();
      });
    }
  }

  // Menampilkan detail pesanan pembeli
  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Pesanan')),
      body: AsyncView<Json>(
        key: _key,
        load: () => repo.myOrder(widget.orderId),
        builder: (context, o, _) {
          final status = o['status'] as String;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OrderHeader(order: o),
              const SizedBox(height: 12),
              OrderTimeline(status: status),
              const SizedBox(height: 12),
              AddressCard(order: o),
              const SizedBox(height: 12),
              OrderItemsCard(order: o),
              const SizedBox(height: 12),
              OrderPaymentCard(order: o),
              const SizedBox(height: 20),
              if (status == 'new')
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                  ),
                  onPressed: _busy ? null : () => _act('cancel', 'Pesanan dibatalkan'),
                  child: const Text('Batalkan Pesanan'),
                ),
              if (status == 'shipped')
                CtaButton(
                  label: 'Pesanan Diterima',
                  loading: _busy,
                  onPressed: () => _act('complete', 'Terima kasih! Pesanan selesai.'),
                ),
              OrderReturnSection(orderId: widget.orderId, orderStatus: status, canRequest: true),
            ],
          );
        },
      ),
    );
  }
}

// Komponen yang juga dipakai di detail pesanan penjual

class OrderHeader extends StatelessWidget {
  const OrderHeader({super.key, required this.order});
  final Json order;

  // Menampilkan nomor, tanggal, dan status pesanan
  @override
  Widget build(BuildContext context) => SectionCard(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('#${order['id']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 2),
              Text(
                '${dateTime(order['createdAt'])} · ${order['storeName']}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
        StatusBadge(order['status']),
      ],
    ),
  );
}

class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.status});
  final String status;

  // Menampilkan tahapan status pesanan
  @override
  Widget build(BuildContext context) {
    if (status == 'cancelled') {
      return const SectionCard(
        child: Row(
          children: [
            Icon(Icons.cancel_outlined, color: AppColors.danger),
            SizedBox(width: 10),
            Text(
              'Pesanan dibatalkan',
              style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }
    const steps = ['new', 'processing', 'shipped', 'completed'];
    final idx = steps.indexOf(status);
    return SectionCard(
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            Column(
              children: [
                Icon(
                  i <= idx ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 22,
                  color: i <= idx ? AppColors.oceanic : AppColors.border,
                ),
                const SizedBox(height: 4),
                Text(
                  orderStatusLabel[steps[i]]!,
                  style: TextStyle(fontSize: 10.5, color: i <= idx ? AppColors.onyx : AppColors.muted),
                ),
              ],
            ),
            if (i < steps.length - 1)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.only(bottom: 16),
                  color: i < idx ? AppColors.oceanic : AppColors.border,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class AddressCard extends StatelessWidget {
  const AddressCard({super.key, required this.order, this.title = 'Alamat Pengiriman'});
  final Json order;
  final String title;

  // Menampilkan alamat pengiriman
  @override
  Widget build(BuildContext context) {
    final a = order['address'] as Json;
    return SectionCard(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_outline, size: 16, color: AppColors.muted),
              const SizedBox(width: 6),
              Text(a['recipient'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ),
          if ((a['phone'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 22, top: 2),
              child: Text(a['phone'], style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_outlined, size: 16, color: AppColors.muted),
              const SizedBox(width: 6),
              Expanded(child: Text(a['address'] ?? '', style: const TextStyle(fontSize: 12.5))),
            ],
          ),
        ],
      ),
    );
  }
}

class OrderItemsCard extends StatelessWidget {
  const OrderItemsCard({super.key, required this.order});
  final Json order;

  // Menampilkan daftar produk pesanan
  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Daftar Produk',
    child: Column(children: [for (final i in (order['items'] as List).cast<Json>()) OrderItemRow(i)]),
  );
}

class OrderPaymentCard extends StatelessWidget {
  const OrderPaymentCard({super.key, required this.order});
  final Json order;

  // Menampilkan rincian pembayaran
  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Pembayaran',
    child: Column(
      children: [
        SummaryRow('Metode pembayaran', order['paymentLabel'] ?? '-'),
        SummaryRow('Pengiriman', order['shippingLabel'] ?? '-'),
        const Divider(height: 16),
        SummaryRow('Subtotal produk', rupiah(order['subtotal'] as int)),
        SummaryRow('Ongkos kirim', rupiah(order['shippingFee'] as int)),
        if ((order['discount'] as int? ?? 0) > 0)
          SummaryRow(
            'Diskon${order['voucherCode'] != null ? ' (${order['voucherCode']})' : ''}',
            '-${rupiah(order['discount'] as int)}',
            valueColor: AppColors.success,
          ),
        const Divider(height: 16),
        SummaryRow('Total Pesanan', rupiah(order['total'] as int), bold: true),
      ],
    ),
  );
}
