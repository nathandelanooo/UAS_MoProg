import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/shop_repository.dart';
import '../core/format.dart';
import '../core/image_source.dart';
import '../core/theme.dart';
import '../state/app_state.dart';

// Logo ShopYu berupa ikon tas dan tulisan
class ShopYuLogo extends StatelessWidget {
  const ShopYuLogo({super.key, this.size = 40, this.color = AppColors.onyx, this.horizontal = true});
  final double size;
  final Color color;
  final bool horizontal;

  // Menampilkan logo ShopYu
  @override
  Widget build(BuildContext context) {
    final icon = Icon(Icons.shopping_bag_outlined, size: size, color: color);
    final text = Text(
      'ShopYu',
      style: TextStyle(fontSize: size * 0.7, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.5),
    );
    return horizontal
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              SizedBox(width: size * 0.2),
              text,
            ],
          )
        : Column(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(height: 6), text]);
  }
}

// Memilih ikon sesuai kategori
IconData categoryIcon(String? category) => switch (category) {
  'Pakaian' => Icons.checkroom_outlined,
  'Sepatu' => Icons.ice_skating_outlined,
  'Tas' => Icons.shopping_bag_outlined,
  'Elektronik' => Icons.watch_outlined,
  _ => Icons.inventory_2_outlined,
};

// Foto produk dari file atau link, ikon kategori bila kosong
class ProductImage extends StatelessWidget {
  const ProductImage({super.key, this.url, this.category, this.size, this.radius = 10, this.iconSize});
  final String? url;
  final String? category;
  final double? size;
  final double radius;
  final double? iconSize;

  // Menampilkan foto produk atau ikon pengganti
  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: const Color(0xFFF3ECE1),
      alignment: Alignment.center,
      child: Icon(
        categoryIcon(category),
        color: AppColors.oceanic.withValues(alpha: 0.75),
        size: iconSize ?? (size != null ? size! * 0.5 : 48),
      ),
    );
    final child = (url == null || url!.isEmpty) ? placeholder : imageFromSource(url!, fallback: placeholder);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: size, height: size, child: child),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final String status;

  // Menampilkan lencana status pesanan
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      'new' => (AppColors.nectarine, AppColors.onyx),
      'processing' => (const Color(0xFFFFE2BF), const Color(0xFF8A4B00)),
      'shipped' => (const Color(0xFFD5ECEF), AppColors.oceanic),
      'completed' => (const Color(0xFFDDF1E4), AppColors.success),
      _ => (const Color(0xFFF6DADA), AppColors.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        orderStatusLabel[status] ?? status,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

// Tombol oranye untuk aksi utama seperti beli, bayar, dan simpan
class CtaButton extends StatelessWidget {
  const CtaButton({super.key, required this.label, required this.onPressed, this.loading = false, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  // Menampilkan tombol oranye
  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.nectarine,
        foregroundColor: AppColors.onyx,
        disabledBackgroundColor: AppColors.nectarine.withValues(alpha: 0.4),
      ),
      onPressed: loading ? null : onPressed,
      child: loading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.onyx),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                Text(label),
              ],
            ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final String? title;
  final Widget? trailing;
  final EdgeInsets padding;

  // Menampilkan kartu dengan judul
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(title!, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 10),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.action});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  // Menampilkan pesan saat data kosong
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.nectarine.withValues(alpha: 0.25), shape: BoxShape.circle),
              child: Icon(icon, size: 40, color: AppColors.oceanic),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  // Menampilkan pesan gagal dan tombol coba lagi
  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.cloud_off_outlined,
    title: 'Gagal memuat data',
    subtitle: error.toString(),
    action: OutlinedButton(
      style: OutlinedButton.styleFrom(minimumSize: const Size(140, 44)),
      onPressed: onRetry,
      child: const Text('Coba lagi'),
    ),
  );
}

// Memuat data lalu menampilkan loading, error, atau hasilnya dengan tarik untuk refresh
class AsyncView<T> extends StatefulWidget {
  const AsyncView({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  // Membuat state AsyncView
  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _future = widget.load();

  // Memuat ulang data
  Future<void> _reload() async {
    final f = widget.load();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  // Menampilkan loading, error, atau data
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) return ErrorRetry(error: snap.error!, onRetry: _reload);
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: AppColors.oceanic));
        return RefreshIndicator(
          color: AppColors.oceanic,
          onRefresh: _reload,
          child: widget.builder(context, snap.data as T, _reload),
        );
      },
    );
  }
}

// Menampilkan pesan singkat di bawah layar
void showMessage(BuildContext context, Object message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message.toString()), backgroundColor: error ? AppColors.danger : AppColors.onyx),
    );
}

// Menjalankan aksi dan menampilkan error sebagai snackbar
Future<bool> runAction(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) showMessage(context, success);
    return true;
  } on AppException catch (e) {
    if (context.mounted) showMessage(context, e.message, error: true);
  } catch (e) {
    if (context.mounted) showMessage(context, e, error: true);
  }
  return false;
}

// Mengambil repository dari widget
ShopRepository repoOf(BuildContext context) => context.read<ShopRepository>();
// Mengambil pengguna yang sedang login
User currentUser(BuildContext context) => context.watch<AuthState>().user!;

class MenuTile extends StatelessWidget {
  const MenuTile({super.key, required this.icon, required this.label, this.onTap, this.color, this.trailing});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final Widget? trailing;

  // Menampilkan satu baris menu
  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: color ?? AppColors.onyx, size: 22),
      title: Text(
        label,
        style: TextStyle(fontSize: 14, color: color ?? AppColors.onyx, fontWeight: FontWeight.w500),
      ),
      trailing: trailing ?? (color == null ? const Icon(Icons.chevron_right, size: 20) : null),
      dense: true,
      visualDensity: const VisualDensity(vertical: 1),
    );
  }
}

class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  // Menampilkan label dan isian
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}

// Baris label dan nilai pada ringkasan
class SummaryRow extends StatelessWidget {
  const SummaryRow(this.label, this.value, {super.key, this.bold = false, this.valueColor});
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  // Menampilkan baris label dan nilai
  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: bold ? 15 : 13, fontWeight: bold ? FontWeight.w700 : FontWeight.w400);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: style.copyWith(color: bold ? AppColors.onyx : AppColors.muted)),
          ),
          Text(value, style: style.copyWith(color: valueColor)),
        ],
      ),
    );
  }
}
