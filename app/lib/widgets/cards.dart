import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/shop_repository.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import 'common.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap});
  final Json product;
  final VoidCallback onTap;

  // Menampilkan kartu produk
  @override
  Widget build(BuildContext context) {
    final wish = context.watch<WishlistState>();
    final id = product['id'] as String;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ProductImage(url: product['imageUrl'], category: product['category'], radius: 0),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => runAction(context, () => wish.toggle(id)),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            wish.contains(id) ? Icons.favorite : Icons.favorite_border,
                            size: 18,
                            color: wish.contains(id) ? AppColors.danger : AppColors.onyx,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['name'],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, height: 1.3),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    rupiah(product['price'] as int),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 14, color: AppColors.nectarine),
                      const SizedBox(width: 2),
                      Text(
                        '${product['rating']} · ${product['sold'] ?? 0} terjual',
                        style: const TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products, required this.onTap, this.shrinkWrap = false});
  final List<Json> products;
  final void Function(Json) onTap;
  final bool shrinkWrap;

  // Menampilkan grid produk
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = (c.maxWidth / 190).floor().clamp(2, 6);
        return GridView.builder(
          shrinkWrap: shrinkWrap,
          physics: shrinkWrap ? const NeverScrollableScrollPhysics() : const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.66,
          ),
          itemCount: products.length,
          itemBuilder: (_, i) => ProductCard(product: products[i], onTap: () => onTap(products[i])),
        );
      },
    );
  }
}

// Kartu pesanan untuk Pesanan Saya dan Pesanan Masuk
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, required this.onTap, this.showBuyer = false});
  final Json order;
  final VoidCallback onTap;
  final bool showBuyer;

  // Menampilkan kartu pesanan
  @override
  Widget build(BuildContext context) {
    final items = (order['items'] as List).cast<Json>();
    final first = items.first;
    final more = items.length - 1;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductImage(url: first['imageUrl'], category: first['category'], size: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '#${order['id']}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                        ),
                        StatusBadge(order['status']),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      showBuyer ? order['buyerName'] : first['name'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                    if (more > 0)
                      Text('+$more produk lainnya', style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                    const SizedBox(height: 4),
                    Text(
                      '${shortDate(order['createdAt'])} · ${rupiah(order['total'] as int)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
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

// Baris produk di ringkasan pesanan
class OrderItemRow extends StatelessWidget {
  const OrderItemRow(this.item, {super.key});
  final Json item;

  // Menampilkan satu baris produk pesanan
  @override
  Widget build(BuildContext context) {
    final variant = [item['color'], item['size']].whereType<String>().join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          ProductImage(url: item['imageUrl'], category: item['category'], size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['name'],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                if (variant.isNotEmpty) Text(variant, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                Text('x${item['qty']} · ${rupiah(item['price'] as int)}', style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
          Text(
            rupiah((item['price'] as int) * (item['qty'] as int)),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
