import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../data/transit.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../util/format.dart';
import 'route_detail_screen.dart';
import 'stop_detail_screen.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const ScreenHeader(
          eyebrow: 'Quick access',
          title: 'Saved',
          subtitle: 'Your daily stops and routes in one place.',
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: AppState.favorites,
            builder: (context, _) {
              return LiveClock(
                seconds: 30,
                builder: (context, now) => _buildList(context, now),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildList(BuildContext context, DateTime now) {
    final favorites = AppState.favorites;
    final transit = AppState.transit;

    final stops = <StopView>[];
    for (final id in favorites.stops) {
      final s = transit.getStop(id);
      if (s != null) stops.add(s);
    }
    final routes = transit.listRoutes().where((r) => favorites.routes.contains(r.id)).toList();

    final List<Widget> children = [];
    if (favorites.loaded && stops.isEmpty && routes.isEmpty) {
      children.add(const EmptyState(
        title: 'Nothing saved yet',
        hint: 'Open a stop or a route and tap Save. It will show up here with the next bus.',
      ));
    }

    if (stops.isNotEmpty) children.add(const SectionTitle('Saved stops'));
    for (var i = 0; i < stops.length; i++) {
      final s = stops[i];
      final deps = transit.departuresAt(s.id, now, limit: 1);
      final next = deps.isEmpty ? null : deps.first;
      final countdown = next == null ? null : formatCountdown(next.minutesAway, next.tomorrow);
      children.add(FadeSlideIn(
        index: i,
        child: AppCard(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => StopDetailScreen(stopId: s.id)),
          ),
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
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      next == null
                          ? 'No buses leave from here'
                          : 'Next: bus ${next.short} at ${formatTime(next.time)}'
                              '${next.tomorrow ? ' (tomorrow)' : ''}',
                      style: const TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              if (countdown != null && countdown != 'Tomorrow')
                Text(
                  countdown,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
            ],
          ),
        ),
      ));
    }

    if (routes.isNotEmpty) children.add(const SectionTitle('Saved routes'));
    for (var i = 0; i < routes.length; i++) {
      final r = routes[i];
      children.add(FadeSlideIn(
        index: i,
        child: AppCard(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => RouteDetailScreen(routeId: r.id)),
          ),
          child: Row(
            children: [
              RouteBadge(short: r.short, agency: r.agency),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.long,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${formatTime(r.firstBus)} - ${formatTime(r.lastBus)}',
                      style: const TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.faint),
            ],
          ),
        ),
      ));
    }

    return ListView(padding: const EdgeInsets.only(top: 4, bottom: 32), children: children);
  }
}
