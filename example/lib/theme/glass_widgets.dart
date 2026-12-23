import 'dart:ui';

import 'package:flutter/material.dart';

/// Atmospheric obsidian (dark) or frosted pearl (light) canvas that gives
/// [GlassPanel] surfaces subtle tonal depth to refract through [BackdropFilter].
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Base architectural gradient (strictly monochrome slate/obsidian — no neon)
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [
                      Color(0xFF0A0C10),
                      Color(0xFF060709),
                      Color(0xFF0D1017),
                    ]
                  : const [
                      Color(0xFFE9EDF4),
                      Color(0xFFF3F5F8),
                      Color(0xFFE3E8F0),
                    ],
            ),
          ),
        ),
        // Subtle top-left silver specular glow
        Positioned(
          top: -110,
          left: -70,
          child: IgnorePointer(
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: isDark
                      ? [
                          Colors.white.withValues(alpha: 0.085),
                          Colors.white.withValues(alpha: 0.0),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.9),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                ),
              ),
            ),
          ),
        ),
        // Subtle bottom-right cool graphite ambient bloom
        Positioned(
          bottom: -140,
          right: -90,
          child: IgnorePointer(
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: isDark
                      ? [
                          const Color(0xFF94A3B8).withValues(alpha: 0.09),
                          const Color(0xFF94A3B8).withValues(alpha: 0.0),
                        ]
                      : [
                          const Color(0xFF94A3B8).withValues(alpha: 0.22),
                          const Color(0xFF94A3B8).withValues(alpha: 0.0),
                        ],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Frosted Liquid Glass surface with [BackdropFilter], subtle vertical sheen,
/// and crisp specular hairline rim.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 16.0,
    this.padding,
    this.blurSigma = 20.0,
    this.elevated = false,
    this.enableBlur,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;
  final bool elevated;

  /// Whether to apply GPU `BackdropFilter` blur. Defaults to [elevated] so
  /// floating headers/HUDs get true optical blur while scrolling list items
  /// avoid 12+ per-frame offscreen GPU blur passes and thermal throttling.
  final bool? enableBlur;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final topFill = isDark
        ? Colors.white.withValues(alpha: elevated ? 0.11 : 0.075)
        : Colors.white.withValues(alpha: elevated ? 0.82 : 0.66);
    final bottomFill = isDark
        ? Colors.white.withValues(alpha: elevated ? 0.045 : 0.03)
        : Colors.white.withValues(alpha: elevated ? 0.56 : 0.44);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: elevated ? 0.18 : 0.12)
        : Colors.white.withValues(alpha: 0.9);

    final bool shouldBlur = (enableBlur ?? elevated) && blurSigma > 0;

    final Widget surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topFill, bottomFill],
        ),
        border: Border.all(color: borderColor, width: 0.9),
        boxShadow: (!shouldBlur || isDark)
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.045),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: child,
    );

    if (!shouldBlur) {
      return surface;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: surface,
      ),
    );
  }
}

/// Monochrome frosted glass icon well (zero rainbow fills).
class GlassIconWell extends StatelessWidget {
  const GlassIconWell({
    super.key,
    required this.icon,
    this.size = 34,
    this.iconSize = 17,
  });

  final IconData icon;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.8),
          width: 0.8,
        ),
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: isDark
            ? Colors.white.withValues(alpha: 0.86)
            : const Color(0xFF18181B),
      ),
    );
  }
}
