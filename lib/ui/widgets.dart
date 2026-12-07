import 'dart:async';

import 'package:flutter/material.dart';

import '../data/transit.dart';
import '../util/format.dart';
import 'theme.dart';

// =====================================================================
//  Bus icon (drawn in code, front view, works at any size and colour)
// =====================================================================

class BusIcon extends StatelessWidget {
  final double size;
  final Color color;
  const BusIcon({super.key, this.size = 28, this.color = AppColors.amts});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _BusPainter(color)),
    );
  }
}

class _BusPainter extends CustomPainter {
  final Color body;
  _BusPainter(this.body);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // wheels (drawn first so the body overlaps them)
    final wheel = Paint()..color = const Color(0xFF1B2433);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.15, h * 0.76, w * 0.17, h * 0.22), Radius.circular(w * 0.05)),
      wheel,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.68, h * 0.76, w * 0.17, h * 0.22), Radius.circular(w * 0.05)),
      wheel,
    );

    // body
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.08, h * 0.05, w * 0.84, h * 0.82), Radius.circular(w * 0.2)),
      Paint()..color = body,
    );

    // route sign on the roof
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.3, h * 0.11, w * 0.4, h * 0.1), Radius.circular(h * 0.04)),
      Paint()..color = const Color(0xFF14223B),
    );

    // windshield with a centre divider
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.17, h * 0.26, w * 0.66, h * 0.34), Radius.circular(w * 0.09)),
      Paint()..color = const Color(0xFFEAF3FF),
    );
    canvas.drawRect(Rect.fromLTWH(w * 0.488, h * 0.26, w * 0.024, h * 0.34), Paint()..color = body);

    // grille and headlights
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.38, h * 0.66, w * 0.24, h * 0.08), Radius.circular(h * 0.03)),
      Paint()..color = const Color(0x40000000),
    );
    final light = Paint()..color = const Color(0xFFFFE08A);
    canvas.drawCircle(Offset(w * 0.27, h * 0.7), w * 0.065, light);
    canvas.drawCircle(Offset(w * 0.73, h * 0.7), w * 0.065, light);
  }

  @override
  bool shouldRepaint(covariant _BusPainter oldDelegate) => oldDelegate.body != body;
}

// =====================================================================
//  Small building blocks
// =====================================================================

/// The bus number as a soft rounded tag in the agency colour.
class RouteBadge extends StatelessWidget {
  final String short;
  final String agency;
  final bool large;
  final bool solid;

  const RouteBadge({
    super.key,
    required this.short,
    required this.agency,
    this.large = false,
    this.solid = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = agencyColor(agency);
    return Container(
      constraints: BoxConstraints(minWidth: large ? 76.0 : 58.0),
      padding: EdgeInsets.symmetric(horizontal: large ? 16.0 : 10.0, vertical: large ? 10.0 : 7.0),
      decoration: BoxDecoration(
        color: solid ? color : agencySoft(agency),
        borderRadius: BorderRadius.circular(large ? 14.0 : 10.0),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          short,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: solid ? Colors.white : color,
            fontWeight: FontWeight.w800,
            fontSize: large ? 22.0 : 15.0,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }
}

class SmallChip extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;
  const SmallChip({
    super.key,
    required this.text,
    this.color = AppColors.primary,
    this.background = AppColors.primarySoft,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
      child: Text(
        text,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink),
      ),
    );
  }
}

/// Friendly empty state with a little bus.
class EmptyState extends StatelessWidget {
  final String title;
  final String? hint;
  final Widget? action;
  const EmptyState({super.key, required this.title, this.hint, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 36, 32, 24),
      child: Column(
        children: [
          const BusIcon(size: 64, color: Color(0xFFC5CEDC)),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(
              hint!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: AppColors.muted, height: 1.4),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}

// =====================================================================
//  Header and search
// =====================================================================

class _Bubble extends StatelessWidget {
  final double size;
  final Color color;
  const _Bubble({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color));
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x26FFFFFF),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

/// Gradient title block with rounded bottom corners, used on every screen.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? eyebrow;
  final VoidCallback? onBack;
  final Widget? child;

  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.onBack,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy, AppColors.navy2],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Stack(
        children: [
          const Positioned(right: -40, top: -40, child: _Bubble(size: 170, color: Color(0x14FFFFFF))),
          const Positioned(right: 70, bottom: -60, child: _Bubble(size: 120, color: Color(0x0DFFFFFF))),
          Padding(
            padding: EdgeInsets.fromLTRB(20, top + 14, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (onBack != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _RoundIconButton(icon: Icons.arrow_back_rounded, onTap: onBack!),
                  ),
                if (eyebrow != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      eyebrow!,
                      style: const TextStyle(
                        color: Color(0xFF9FB4E8),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(subtitle!, style: const TextStyle(color: Color(0xFFB8C6E6), fontSize: 14, height: 1.3)),
                  ),
                if (child != null) child!,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SearchBox extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  const SearchBox({super.key, required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: softShadow,
        ),
        child: TextField(
          onChanged: onChanged,
          autocorrect: false,
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 16, color: AppColors.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: AppColors.faint),
            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.muted),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
          ),
        ),
      ),
    );
  }
}

/// Sliding segmented control (the white pill glides to the chosen option).
class SegmentedTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const SegmentedTabs({super.key, required this.labels, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final n = labels.length;
    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(14)),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment(n <= 1 ? 0.0 : -1.0 + 2.0 * index / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              child: Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(i),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: TextStyle(
                          color: i == index ? AppColors.navy : const Color(0xFFD5DEF5),
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                        child: Text(labels[i]),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Rounded button. [dark] is the version used on top of the gradient header.
class PillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool on;
  final bool dark;

  const PillButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.on = false,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    if (dark) {
      bg = on ? Colors.white : const Color(0x26FFFFFF);
      fg = on ? AppColors.navy : Colors.white;
    } else {
      bg = on ? AppColors.primary : AppColors.primarySoft;
      fg = on ? Colors.white : AppColors.primary;
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(24)),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 14)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================
//  Cards and animation helpers
// =====================================================================

/// White rounded card with a soft shadow that shrinks slightly when pressed.
class AppCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final bool highlight;

  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 10),
    this.highlight = false,
  });

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Padding(
      padding: widget.margin,
      child: AnimatedScale(
        scale: _down ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: radius,
            boxShadow: softShadow,
            border: widget.highlight ? Border.all(color: AppColors.primary, width: 1.5) : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: widget.onTap,
              onHighlightChanged: (v) {
                if (widget.onTap != null) setState(() => _down = v);
              },
              child: Padding(padding: widget.padding, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades and slides its child up when it first appears. [index] staggers a list.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final capped = index < 0 ? 0 : (index > 8 ? 8 : index);
    final delay = capped * 45;
    final total = 380 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1.0, curve: Curves.easeOutCubic),
      builder: (context, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: c),
      ),
      child: child,
    );
  }
}

/// A dot with a soft ring that keeps expanding and fading ("live" indicator).
class PulseDot extends StatefulWidget {
  final Color color;
  final double size;
  const PulseDot({super.key, this.color = AppColors.live, this.size = 10});

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s * 2.6,
      height: s * 2.6,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final ring = s + s * 1.6 * t;
              return Opacity(
                opacity: (1 - t) * 0.5,
                child: Container(
                  width: ring,
                  height: ring,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
                ),
              );
            },
          ),
          Container(
            width: s,
            height: s,
            decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
          ),
        ],
      ),
    );
  }
}

/// Bus marker for the live map: white circle with the bus icon, a pulsing ring
/// and the route number as a small tag.
class LiveBusMarker extends StatefulWidget {
  final String short;
  final String agency;
  final bool selected;
  final VoidCallback onTap;
  const LiveBusMarker({
    super.key,
    required this.short,
    required this.agency,
    required this.selected,
    required this.onTap,
  });

  @override
  State<LiveBusMarker> createState() => _LiveBusMarkerState();
}

class _LiveBusMarkerState extends State<LiveBusMarker> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = agencyColor(widget.agency);
    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: 64,
        height: 64,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final t = _c.value;
                final ring = 40.0 + 22.0 * t;
                return Opacity(
                  opacity: (1 - t) * 0.4,
                  child: Container(
                    width: ring,
                    height: ring,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                  ),
                );
              },
            ),
            AnimatedScale(
              scale: widget.selected ? 1.18 : 1.0,
              duration: const Duration(milliseconds: 200),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(color: widget.selected ? color : Colors.white, width: 2.5),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3)),
                  ],
                ),
                child: Center(child: BusIcon(size: 26, color: color)),
              ),
            ),
            Positioned(
              top: 2,
              right: 0,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 40),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  widget.short,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rebuilds its child with the current time every [seconds] seconds (live countdowns).
class LiveClock extends StatefulWidget {
  final int seconds;
  final Widget Function(BuildContext context, DateTime now) builder;
  const LiveClock({super.key, this.seconds = 30, required this.builder});

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(Duration(seconds: widget.seconds), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}

// =====================================================================
//  List cards for stops and departures
// =====================================================================

/// A stop in a list: name, the bus numbers that serve it and (optionally) distance.
class StopCard extends StatelessWidget {
  final StopView stop;
  final VoidCallback onTap;
  final int index;
  const StopCard({super.key, required this.stop, required this.onTap, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final shown = stop.routes.take(4).toList();
    final more = stop.routes.length - shown.length;
    return FadeSlideIn(
      index: index,
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.location_on_rounded, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stop.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final r in shown) SmallChip(text: r),
                      if (more > 0)
                        SmallChip(text: '+$more', color: AppColors.muted, background: AppColors.bg),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (stop.meters != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDistance(stop.meters!),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                  const Text('away', style: TextStyle(fontSize: 11, color: AppColors.muted)),
                ],
              )
            else
              const Icon(Icons.chevron_right_rounded, color: AppColors.faint),
          ],
        ),
      ),
    );
  }
}

/// One upcoming bus at a stop, with a big countdown.
class DepartureCard extends StatelessWidget {
  final Departure item;
  final VoidCallback onTap;
  final int index;
  const DepartureCard({super.key, required this.item, required this.onTap, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final inMinutes = !item.tomorrow && item.minutesAway > 0 && item.minutesAway < 60;
    final isNow = !item.tomorrow && item.minutesAway <= 0;

    Widget right;
    if (isNow) {
      right = const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PulseDot(color: AppColors.amts, size: 8),
          Text('Now', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.amts)),
        ],
      );
    } else if (inMinutes) {
      right = Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  '${item.minutesAway}',
                  key: ValueKey<int>(item.minutesAway),
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
              ),
              const SizedBox(width: 3),
              const Text('min', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted)),
            ],
          ),
          Text(formatTime(item.time), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      );
    } else {
      right = Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatTime(item.time),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          if (item.tomorrow) const Text('Tomorrow', style: TextStyle(fontSize: 12, color: AppColors.warn)),
        ],
      );
    }

    return FadeSlideIn(
      index: index,
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            RouteBadge(short: item.short, agency: item.agency),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'To ${item.headsign}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  const SizedBox(height: 3),
                  Text(item.agency, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            right,
          ],
        ),
      ),
    );
  }
}

/// Small icon + text pair used for route details ("35 stops").
class MetaText extends StatelessWidget {
  final IconData icon;
  final String text;
  const MetaText({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.faint),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
      ],
    );
  }
}
