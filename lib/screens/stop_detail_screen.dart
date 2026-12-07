import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/app_state.dart';
import '../data/transit.dart';
import '../ui/widgets.dart';
import 'route_detail_screen.dart';

class StopDetailScreen extends StatelessWidget {
  final String stopId;
  const StopDetailScreen({super.key, required this.stopId});

  Future<void> _openMaps(StopView stop) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${stop.lat},${stop.lon}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // no maps app or browser available: nothing to do
    }
  }

  @override
  Widget build(BuildContext context) {
    final stop = AppState.transit.getStop(stopId);
    if (stop == null) {
      return Scaffold(
        body: Column(
          children: [
            ScreenHeader(title: 'Stop', onBack: () => Navigator.of(context).pop()),
            const EmptyState(title: 'This stop was not found'),
          ],
        ),
      );
    }

    return Scaffold(
      body: Column(
        children: [
          ScreenHeader(
            eyebrow: 'Bus stop',
            title: stop.name,
            subtitle: 'Buses: ${stop.routes.join(', ')}',
            onBack: () => Navigator.of(context).pop(),
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                children: [
                  ListenableBuilder(
                    listenable: AppState.favorites,
                    builder: (context, _) {
                      final saved = AppState.favorites.isStopSaved(stopId);
                      return PillButton(
                        dark: true,
                        on: saved,
                        label: saved ? 'Saved' : 'Save stop',
                        icon: saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        onTap: () => AppState.favorites.toggleStop(stopId),
                      );
                    },
                  ),
                  const SizedBox(width: 10),
                  PillButton(
                    dark: true,
                    label: 'Open in Maps',
                    icon: Icons.map_outlined,
                    onTap: () => _openMaps(stop),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: LiveClock(
              seconds: 30, // refresh the countdowns every 30 seconds
              builder: (context, now) {
                final departures = AppState.transit.departuresAt(stopId, now, limit: 25);
                return ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    const SectionTitle('Next buses'),
                    if (departures.isEmpty)
                      const EmptyState(
                        title: 'No buses leave from this stop',
                        hint: 'Buses that end their trip here are not listed.',
                      )
                    else
                      for (var i = 0; i < departures.length; i++)
                        DepartureCard(
                          item: departures[i],
                          index: i,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => RouteDetailScreen(routeId: departures[i].routeId),
                            ),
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
