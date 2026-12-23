import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

class PropertyItem {
  final String title;
  final String location;
  final double rating;
  final int reviews;
  final double pricePerNight;
  final String category;
  final IconData icon;

  const PropertyItem({
    required this.title,
    required this.location,
    required this.rating,
    required this.reviews,
    required this.pricePerNight,
    required this.category,
    required this.icon,
  });
}

class CatalogSearchScreen extends StatefulWidget {
  const CatalogSearchScreen({super.key});

  @override
  State<CatalogSearchScreen> createState() => _CatalogSearchScreenState();
}

class _CatalogSearchScreenState extends State<CatalogSearchScreen> {
  final RefreshController _refreshController = RefreshController();
  String _selectedCategory = 'All';
  String _searchQuery = '';

  static const List<PropertyItem> _rawProperties = [
    PropertyItem(
      title: 'Minimalist Glass Villa',
      location: 'Da Lat, Lam Dong',
      rating: 4.96,
      reviews: 128,
      pricePerNight: 120.0,
      category: 'Villas',
      icon: Icons.villa_outlined,
    ),
    PropertyItem(
      title: 'Modern Sunset Loft Studio',
      location: 'District 1, Ho Chi Minh City',
      rating: 4.88,
      reviews: 240,
      pricePerNight: 65.0,
      category: 'Apartments',
      icon: Icons.apartment_outlined,
    ),
    PropertyItem(
      title: 'Oceanfront Eco Bungalow',
      location: 'Phu Quoc Island',
      rating: 4.92,
      reviews: 94,
      pricePerNight: 95.0,
      category: 'Beachfront',
      icon: Icons.beach_access_outlined,
    ),
    PropertyItem(
      title: 'Pine Forest Wooden Cabin',
      location: 'Sapa, Lao Cai',
      rating: 4.85,
      reviews: 76,
      pricePerNight: 55.0,
      category: 'Cabins',
      icon: Icons.cabin_outlined,
    ),
    PropertyItem(
      title: 'Skyline Penthouse with Infinity Pool',
      location: 'Tay Ho, Hanoi',
      rating: 4.98,
      reviews: 310,
      pricePerNight: 210.0,
      category: 'Apartments',
      icon: Icons.pool_outlined,
    ),
  ];

  late List<PropertyItem> _filteredList;

  @override
  void initState() {
    super.initState();
    _applyFilter();
  }

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }

  void _applyFilter() {
    setState(() {
      _filteredList = _rawProperties.where((p) {
        final matchesCat =
            _selectedCategory == 'All' || p.category == _selectedCategory;
        final matchesQuery = _searchQuery.isEmpty ||
            p.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            p.location.toLowerCase().contains(_searchQuery.toLowerCase());
        return matchesCat && matchesQuery;
      }).toList();
    });
  }

  Future<void> _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    _applyFilter();
    _refreshController.refreshCompleted();
  }

  Future<void> _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    final count = _filteredList.length;
    setState(() {
      _filteredList.addAll([
        PropertyItem(
          title: 'Boutique Heritage Suite #${count + 1}',
          location: 'Hoi An Ancient Town',
          rating: 4.90,
          reviews: 58,
          pricePerNight: 85.0,
          category: 'Villas',
          icon: Icons.holiday_village_outlined,
        ),
        PropertyItem(
          title: 'Lakeview Glamping Dome #${count + 2}',
          location: 'Tuyen Lam Lake, Da Lat',
          rating: 4.87,
          reviews: 42,
          pricePerNight: 70.0,
          category: 'Cabins',
          icon: Icons.nature_people_outlined,
        ),
      ]);
    });
    _refreshController.loadComplete();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF141417) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF27272A) : const Color(0xFFE2E8F0);
    final secondaryText =
        isDark ? const Color(0xFFA1A1AA) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search & Filter Properties'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Sticky Search Input Box
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search destination, villa, or city...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  filled: true,
                  fillColor: isDark
                      ? const Color(0xFF1E1E24)
                      : const Color(0xFFF1F5F9),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (val) {
                  _searchQuery = val;
                  _applyFilter();
                },
              ),
            ),

            // Horizontal Filter Category Chips
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  'All',
                  'Villas',
                  'Apartments',
                  'Beachfront',
                  'Cabins'
                ].map((cat) {
                  final isSelected = _selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: isSelected,
                      onSelected: (val) {
                        if (val) {
                          setState(() {
                            _selectedCategory = cat;
                          });
                          _applyFilter();
                          _refreshController.requestRefresh();
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 8),

            // SmartScroll Property Feed
            Expanded(
              child: SmartScroll(
                controller: _refreshController,
                enablePullDown: true,
                enablePullUp: true,
                header: PlatformHeader(),
                footer: const ClassicFooter(
                  loadingText: 'Finding more properties...',
                ),
                onRefresh: _onRefresh,
                onLoading: _onLoading,
                child: _filteredList.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.search_off,
                                size: 48, color: Colors.grey),
                            const SizedBox(height: 12),
                            const Text(
                              'No properties found',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Try changing filters or search terms',
                              style:
                                  TextStyle(color: secondaryText, fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: _filteredList.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final item = _filteredList[index];

                          return Container(
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Image Placeholder
                                Container(
                                  height: 140,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF1E1E24)
                                        : const Color(0xFFE2E8F0),
                                    borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(15)),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    item.icon,
                                    size: 48,
                                    color: isDark
                                        ? const Color(0xFF38BDF8)
                                        : const Color(0xFF0284C7),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.title,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const Icon(Icons.star,
                                              size: 14,
                                              color: Color(0xFFF59E0B)),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${item.rating}',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700),
                                          ),
                                          Text(
                                            ' (${item.reviews})',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: secondaryText),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.location,
                                        style: TextStyle(
                                            fontSize: 12, color: secondaryText),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Text(
                                            '\$${item.pricePerNight.toInt()}',
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          Text(
                                            ' / night',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: secondaryText),
                                          ),
                                          const Spacer(),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? const Color(0xFF0369A1)
                                                      .withValues(alpha: 0.25)
                                                  : const Color(0xFFE0F2FE),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              item.category,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: isDark
                                                    ? const Color(0xFF38BDF8)
                                                    : const Color(0xFF0284C7),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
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
