import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

class ProductItem {
  final String id;
  final String title;
  final String brand;
  final double price;
  final double? originalPrice;
  final double rating;
  final int reviewsCount;
  final IconData icon;

  const ProductItem({
    required this.id,
    required this.title,
    required this.brand,
    required this.price,
    this.originalPrice,
    required this.rating,
    required this.reviewsCount,
    required this.icon,
  });
}

class EcommerceStoreScreen extends StatefulWidget {
  const EcommerceStoreScreen({super.key});

  @override
  State<EcommerceStoreScreen> createState() => _EcommerceStoreScreenState();
}

class _EcommerceStoreScreenState extends State<EcommerceStoreScreen> {
  final RefreshController _refreshController = RefreshController();
  String _selectedCategory = 'All';

  final List<String> _categories = [
    'All',
    'Audio',
    'Keyboards',
    'Cameras',
    'Bags',
  ];

  late List<ProductItem> _products;
  int _page = 1;

  static const List<ProductItem> _initialCatalog = [
    ProductItem(
      id: '1',
      title: 'AirPods Max Space Gray',
      brand: 'Apple',
      price: 549.0,
      rating: 4.8,
      reviewsCount: 1420,
      icon: Icons.headphones_outlined,
    ),
    ProductItem(
      id: '2',
      title: 'WH-1000XM5 ANC',
      brand: 'Sony',
      price: 398.0,
      originalPrice: 449.0,
      rating: 4.9,
      reviewsCount: 2850,
      icon: Icons.headset_mic_outlined,
    ),
    ProductItem(
      id: '3',
      title: 'Q1 Pro Custom Wireless',
      brand: 'Keychron',
      price: 198.0,
      rating: 4.7,
      reviewsCount: 640,
      icon: Icons.keyboard_outlined,
    ),
    ProductItem(
      id: '4',
      title: 'X100VI Digital Compact',
      brand: 'Fujifilm',
      price: 1599.0,
      rating: 5.0,
      reviewsCount: 310,
      icon: Icons.camera_alt_outlined,
    ),
    ProductItem(
      id: '5',
      title: 'Apex 26L Daypack',
      brand: 'Bellroy',
      price: 289.0,
      originalPrice: 349.0,
      rating: 4.6,
      reviewsCount: 890,
      icon: Icons.backpack_outlined,
    ),
    ProductItem(
      id: '6',
      title: 'Studio Display 27" 5K',
      brand: 'Apple',
      price: 1599.0,
      rating: 4.7,
      reviewsCount: 520,
      icon: Icons.desktop_windows_outlined,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _products = List.from(_initialCatalog);
  }

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;

    setState(() {
      _page = 1;
      _products = List.from(_initialCatalog)
        ..shuffle(); // Simulate updated store deals
    });
    _refreshController.refreshCompleted();
    _refreshController.resetNoData();
  }

  Future<void> _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;

    if (_page >= 3) {
      _refreshController.loadNoData();
      return;
    }

    setState(() {
      _page++;
      _products.addAll([
        ProductItem(
          id: '${_products.length + 1}',
          title: 'MX Master 3S Graphite',
          brand: 'Logitech',
          price: 99.0,
          rating: 4.9,
          reviewsCount: 4200,
          icon: Icons.mouse_outlined,
        ),
        ProductItem(
          id: '${_products.length + 2}',
          title: 'Nomad Base One Max MagSafe',
          brand: 'Nomad',
          price: 149.0,
          originalPrice: 175.0,
          rating: 4.8,
          reviewsCount: 340,
          icon: Icons.battery_charging_full_outlined,
        ),
      ]);
    });
    _refreshController.loadComplete();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? const Color(0xFF27272A) : const Color(0xFFE2E8F0);
    final cardBg = isDark ? const Color(0xFF141417) : Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Storefront & Catalog'),
        actions: [
          IconButton(
            icon: const Icon(Icons.shopping_bag_outlined),
            onPressed: () {},
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Category Selector
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  final isSelected = category == _selectedCategory;
                  return ChoiceChip(
                    label: Text(category),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _selectedCategory = category);
                      }
                    },
                  );
                },
              ),
            ),

            // SmartScroll Catalog
            Expanded(
              child: SmartScroll(
                controller: _refreshController,
                enablePullDown: true,
                enablePullUp: true,
                header: PlatformHeader(),
                footer: const ClassicFooter(
                  loadingText: 'Loading catalog drops...',
                  noDataText: 'End of catalog · All items loaded',
                ),
                onRefresh: _onRefresh,
                onLoading: _onLoading,
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.72,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: _products.length,
                  itemBuilder: (context, index) {
                    final item = _products[index];
                    return Container(
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Icon / Image placeholder
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1E1E24)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Icon(
                                  item.icon,
                                  size: 48,
                                  color: isDark
                                      ? Colors.white70
                                      : const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.brand.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: isDark
                                  ? Colors.grey
                                  : const Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '\$${item.price.toStringAsFixed(0)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (item.originalPrice != null) ...[
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          '\$${item.originalPrice!.toStringAsFixed(0)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            decoration:
                                                TextDecoration.lineThrough,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.star_rounded,
                                size: 15,
                                color: Color(0xFFF59E0B),
                              ),
                              Text(
                                item.rating.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
