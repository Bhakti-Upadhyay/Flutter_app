import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../data/transit.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../util/format.dart';
import 'live_screen.dart';
import 'stop_detail_screen.dart';

class RouteDetailScreen extends StatefulWidget {
  final String routeId;
  const RouteDetailScreen({super.key, required this.routeId});

  @override
  State<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends State<RouteDetailScreen> {
  int? _picked; // the departure the user tapped (null = follow the next bus)

  @override
  Widget build(BuildContext context) {
    final info = AppState.transit.getRoute(widget.routeId, DateTime.now());
    if (info == null) {
      return Scaffold(
        body: Column(
          children: [
            ScreenHeader(title: 'Route', onBack: () => Navigator.of(context).pop()),
            const EmptyState(title: 'This route was not found'),
          ],
        ),
      );
    }
    if (info.trips.isEmpty) {
      return Scaffold(
        body: Column(
          children: [
            ScreenHeader(title: 'Bus ${info.short}', onBack: () => Navigator.of(context).pop()),
            const EmptyState(title: 'No buses run on this route today'),
          ],
        ),
      );
    }

    final selected = _picked ?? (info.nextTripIndex >= 0 ? info.nextTripIndex : 0);
    final trip = info.trips[selected];

    return Scaffold(
      body: Column(
        children: [
          ScreenHeader(
            eyebrow: '${info.agency} · ${info.stops.length} stops · ${info.trips.length} trips today',
            title: 'Bus ${info.short}',
            subtitle: info.long,
            onBack: () => Navigator.of(context).pop(),
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                children: [
                  ListenableBuilder(
                    listenable: AppState.favorites,
                    builder: (context, _) {
                      final saved = AppState.favorites.isRouteSaved(widget.routeId);
                      return PillButton(
                        dark: true,
                        on: saved,
                        label: saved ? 'Saved' : 'Save route',
                        icon: saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        onTap: () => AppState.favorites.toggleRoute(widget.routeId),
                      );
                    },
                  ),
                  const SizedBox(width: 10),
                  PillButton(
                    dark: true,
                    label: 'Track live',
                    icon: Icons.directions_bus_rounded,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => LiveScreen(routeId: widget.routeId)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: LiveClock(
              seconds: 30,
              builder: (context, now) {
                final nowSec = now.hour * 3600 + now.minute * 60;
                final times = trip.times;
                final live = nowSec >= times.first && nowSec <= times.last;

                // index of the last stop this bus has already passed (-1 if not running)
                var lastPassed = -1;
                if (live) {
                  for (var i = 0; i < times.length; i++) {
                    if (times[i] <= nowSec) lastPassed = i;
                  }
                }

                return ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    if (live && lastPassed >= 0 && lastPassed < info.stops.length - 1)
                      _RunningCard(
                        agency: info.agency,
                        from: info.stops[lastPassed].name,
                        to: info.stops[lastPassed + 1].name,
                        toTime: times[lastPassed + 1],
                        minutes: ((times[lastPassed + 1] - nowSec) / 60).ceil(),
                      ),
                    SectionTitle('Departures from ${info.stops.first.name}'),
                    SizedBox(
                      height: 64,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: info.trips.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) => _TripChip(
                          time: info.trips[i].times.first,
                          selected: i == selected,
                          isNext: i == info.nextTripIndex,
                          onTap: () => setState(() => _picked = i),
                        ),
                      ),
                    ),
                    if (info.nextTripIndex == -1)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                        child: Text(
                          'All buses have left for today. Showing the full day.',
                          style: TextStyle(color: AppColors.warn, fontSize: 13),
                        ),
                      ),
                    SectionTitle('Stops for the ${formatTime(times.first)} bus'),
                    AppCard(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          for (final s in info.stops)
                            _TimelineRow(
                              stop: s,
                              time: times[s.pos],
                              agency: info.agency,
                              isFirst: s.pos == 0,
                              isLast: s.pos == info.stops.length - 1,
                              passed: live && s.pos <= lastPassed,
                              isNext: live && s.pos == lastPassed + 1,
                              minutesAway: ((times[s.pos] - nowSec) / 60).ceil(),
                              nextPassed: live && s.pos + 1 <= lastPassed,
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// "This bus is on the road" summary shown when the chosen departure is running now.
class _RunningCard extends StatelessWidget {
  final String agency;
  final String from;
  final String to;
  final int toTime;
  final int minutes;
  const _RunningCard({
    required this.agency,
    required this.from,
    required this.to,
    required this.toTime,
    required this.minutes,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: AppCard(
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: agencySoft(agency), borderRadius: BorderRadius.circular(14)),
              child: Center(child: BusIcon(size: 30, color: agencyColor(agency))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      PulseDot(size: 7),
                      Text(
                        'On the road now',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.live),
                      ),
                    ],
                  ),
                  Text(
                    'Left $from',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, color: AppColors.muted),
                  ),
                  Text(
                    'Next: $to at ${formatTime(toTime)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  minutes <= 0 ? 'Now' : '$minutes',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
                if (minutes > 0) const Text('min', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TripChip extends StatelessWidget {
  final int time;
  final bool selected;
  final bool isNext;
  final VoidCallback onTap;
  const _TripChip({required this.time, required this.selected, required this.isNext, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : AppColors.card,
          borderRadius: BorderRadius.circular(14),
          boxShadow: softShadow,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              formatTime(time),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : AppColors.ink,
              ),
            ),
            if (isNext)
              Text(
                'Next bus',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? const Color(0xFF9FB4E8) : AppColors.amts,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final RouteStop stop;
  final int time;
  final String agency;
  final bool isFirst;
  final bool isLast;
  final bool passed; // the running bus has already left this stop
  final bool isNext; // the running bus is heading here
  final int minutesAway;
  final bool nextPassed;

  const _TimelineRow({
    required this.stop,
    required this.time,
    required this.agency,
    required this.isFirst,
    required this.isLast,
    required this.passed,
    required this.isNext,
    required this.minutesAway,
    required this.nextPassed,
  });

  @override
  Widget build(BuildContext context) {
    final color = agencyColor(agency);
    final track = agencyTrack(agency);
    final textColor = passed ? AppColors.faint : AppColors.ink;

    // the line above this stop is "covered" when the bus has reached this stop
    final topColor = isFirst ? Colors.transparent : (passed ? color : track);
    // the line below is covered when the bus has also passed the next stop
    final bottomColor = isLast ? Colors.transparent : (nextPassed ? color : track);

    Widget dot;
    if (isNext) {
      dot = PulseDot(color: color, size: 12);
    } else {
      dot = Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: (passed || isFirst || isLast) ? color : AppColors.card,
          border: Border.all(color: passed ? color : track, width: 3),
        ),
      );
    }

    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => StopDetailScreen(stopId: stop.id)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(width: 14),
            SizedBox(
              width: 76,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  formatTime(time),
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textColor),
                ),
              ),
            ),
            SizedBox(
              width: 30,
              child: Column(
                children: [
                  Expanded(child: Container(width: 4, color: topColor)),
                  dot,
                  Expanded(child: Container(width: 4, color: bottomColor)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      stop.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                    if (isNext)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          minutesAway <= 0 ? 'Arriving now' : 'Next stop · in $minutesAway min',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }
}
