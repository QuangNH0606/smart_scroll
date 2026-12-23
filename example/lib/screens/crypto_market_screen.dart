import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

class AssetQuote {
  final String symbol;
  final String name;
  final double price;
  final double change24h;
  final String marketCap;
  final IconData icon;

  const AssetQuote({
    required this.symbol,
    required this.name,
    required this.price,
    required this.change24h,
    required this.marketCap,
    required this.icon,
  });
}

class CryptoMarketScreen extends StatefulWidget {
  const CryptoMarketScreen({super.key});

  @override
  State<CryptoMarketScreen> createState() => _CryptoMarketScreenState();
}

class _CryptoMarketScreenState extends State<CryptoMarketScreen> {
  final RefreshController _refreshController = RefreshController();
  final math.Random _random = math.Random();

  late List<AssetQuote> _assets;
  double _totalPortfolio = 84250.75;
  double _dailyPnLPercent = 3.42;

  static const List<AssetQuote> _baseAssets = [
    AssetQuote(
      symbol: 'BTC',
      name: 'Bitcoin',
      price: 89450.0,
      change24h: 4.12,
      marketCap: '\$1.76T',
      icon: Icons.currency_bitcoin,
    ),
    AssetQuote(
      symbol: 'ETH',
      name: 'Ethereum',
      price: 3420.50,
      change24h: 2.85,
      marketCap: '\$410B',
      icon: Icons.diamond_outlined,
    ),
    AssetQuote(
      symbol: 'SOL',
      name: 'Solana',
      price: 184.20,
      change24h: -1.45,
      marketCap: '\$86B',
      icon: Icons.bolt,
    ),
    AssetQuote(
      symbol: 'NVDA',
      name: 'NVIDIA Corp',
      price: 128.40,
      change24h: 5.62,
      marketCap: '\$3.15T',
      icon: Icons.memory,
    ),
    AssetQuote(
      symbol: 'AAPL',
      name: 'Apple Inc',
      price: 228.15,
      change24h: 0.85,
      marketCap: '\$3.48T',
      icon: Icons.phone_iphone,
    ),
    AssetQuote(
      symbol: 'TSLA',
      name: 'Tesla Inc',
      price: 254.30,
      change24h: -3.18,
      marketCap: '\$810B',
      icon: Icons.electric_car_outlined,
    ),
    AssetQuote(
      symbol: 'GLD',
      name: 'Physical Gold',
      price: 2650.0,
      change24h: 0.45,
      marketCap: '\$16.2T',
      icon: Icons.layers_outlined,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _assets = List.from(_baseAssets);
  }

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    // Simulate real-time quote fetching
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;

    setState(() {
      _assets = _baseAssets.map((asset) {
        final deltaVariance = (_random.nextDouble() - 0.48) * 1.5;
        final newChange =
            double.parse((asset.change24h + deltaVariance).toStringAsFixed(2));
        final newPrice = asset.price * (1 + newChange / 100);
        return AssetQuote(
          symbol: asset.symbol,
          name: asset.name,
          price: double.parse(newPrice.toStringAsFixed(2)),
          change24h: newChange,
          marketCap: asset.marketCap,
          icon: asset.icon,
        );
      }).toList();

      final pnlVariance = (_random.nextDouble() - 0.45) * 500;
      _totalPortfolio += pnlVariance;
      _dailyPnLPercent = double.parse(
          (_dailyPnLPercent + (_random.nextDouble() - 0.5)).toStringAsFixed(2));
    });

    _refreshController.refreshCompleted();
  }

  Future<void> _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    setState(() {
      _assets.addAll(const [
        AssetQuote(
          symbol: 'AVAX',
          name: 'Avalanche',
          price: 32.40,
          change24h: 1.85,
          marketCap: '\$12.8B',
          icon: Icons.ac_unit,
        ),
        AssetQuote(
          symbol: 'AMZN',
          name: 'Amazon.com',
          price: 186.25,
          change24h: -0.62,
          marketCap: '\$1.94T',
          icon: Icons.local_shipping_outlined,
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Markets & Portfolio'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'Manual Refresh',
            onPressed: () => _refreshController.requestRefresh(),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Portfolio Summary Banner
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TOTAL BALANCE',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color:
                                isDark ? Colors.grey : const Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '\$${_totalPortfolio.toStringAsFixed(2)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _dailyPnLPercent >= 0
                          ? const Color(0xFF10B981).withValues(alpha: 0.12)
                          : const Color(0xFFEF4444).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _dailyPnLPercent >= 0
                              ? Icons.arrow_upward
                              : Icons.arrow_downward,
                          size: 13,
                          color: _dailyPnLPercent >= 0
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_dailyPnLPercent >= 0 ? '+' : ''}${_dailyPnLPercent.toStringAsFixed(2)}%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _dailyPnLPercent >= 0
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // SmartScroll Asset List
            Expanded(
              child: SmartScroll(
                controller: _refreshController,
                enablePullDown: true,
                enablePullUp: true,
                header: PlatformHeader(),
                footer: const ClassicFooter(
                  loadingText: 'Syncing live quotes...',
                ),
                onRefresh: _onRefresh,
                onLoading: _onLoading,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _assets.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final asset = _assets[index];
                    final isPositive = asset.change24h >= 0;

                    return Container(
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E1E24)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(asset.icon, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  asset.symbol,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  asset.name,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? Colors.grey
                                        : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '\$${asset.price.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${isPositive ? '+' : ''}${asset.change24h.toStringAsFixed(2)}%',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isPositive
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFEF4444),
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
