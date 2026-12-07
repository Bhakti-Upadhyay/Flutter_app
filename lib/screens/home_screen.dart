import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../data/app_state.dart';
import '../data/transit.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../util/format.dart';
import 'stop_detail_screen.dart';

enum _LocState { idle, loading, denied, error }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _query = '';
  List<StopView>? _nearby;
  _LocState _loc = _LocState.idle;

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _openStop(StopView stop) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => StopDetailScreen(stopId: stop.id)),
    );
  }

  Future<void> _findNearby() async {
    setState(() => _loc = _LocState.loading);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        if (mounted) setState(() => _loc = _LocState.error);
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => _loc = _LocState.denied);
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _nearby = AppState.transit.nearestStops(pos.latitude, pos.longitude, limit: 5);
        _loc = _LocState.idle;
      });
    } catch (_) {
      if (mounted) setState(() => _loc = _LocState.error);
    }
  }

  Widget _note(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Text(text, style: const TextStyle(color: AppColors.warn, fontSize: 13.5)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final transit = AppState.transit;
    final searching = _query.trim().isNotEmpty;
    final results = searching ? transit.searchStops(_query) : <StopView>[];

    final List<Widget> body = [];
    if (searching) {
      if (results.isEmpty) {
        body.add(const EmptyState(
          title: 'No stop with that name',
          hint: 'Check the spelling or search a shorter part of the name.',
        ));
      } else {
        body.add(SectionTitle('${results.length} stops found'));
        for (var i = 0; i < results.length; i++) {
          body.add(StopCard(stop: results[i], index: i, onTap: () => _openStop(results[i])));
        }
      }
    } else {
      body.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: PillButton(
            label: _loc == _LocState.loading ? 'Finding you…' : 'Stops near me',
            icon: Icons.my_location_rounded,
            onTap: () {
              if (_loc != _LocState.loading) _findNearby();
            },
          ),
        ),
      ));
      body.add(const SizedBox(height: 8));
      if (_loc == _LocState.denied) {
        body.add(_note('Location permission was denied. Allow it in your phone settings, or search a stop by name.'));
      }
      if (_loc == _LocState.error) {
        body.add(_note('Could not read your location. Turn on GPS and try again.'));
      }
      if (_nearby != null) {
        body.add(const SectionTitle('Near you'));
        for (var i = 0; i < _nearby!.length; i++) {
          final s = _nearby![i];
          body.add(StopCard(stop: s, index: i, onTap: () => _openStop(s)));
        }
      }

      body.add(_SavedStopsRow(onOpen: _openStop));

      body.add(const SectionTitle('Busiest stops'));
      final busiest = transit.busiestStops();
      for (var i = 0; i < busiest.length; i++) {
        body.add(StopCard(stop: busiest[i], index: i, onTap: () => _openStop(busiest[i])));
      }
      body.add(Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        child: Text(
          '${transit.routeCount} routes · ${transit.stopCount} stops · ${transit.tripCount} trips a day\n'
          'Works without internet',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.faint, fontSize: 12.5, height: 1.5),
        ),
      ));
    }

    return Column(
      children: [
        ScreenHeader(
          eyebrow: _greeting(),
          title: 'Where are you headed?',
          child: SearchBox(
            hint: 'Search a stop, e.g. Lal Darwaja',
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 28),
            children: body,
          ),
        ),
      ],
    );
  }
}

/// Horizontal strip of the user's saved stops with the next bus for each.
class _SavedStopsRow extends StatelessWidget {
  final void Function(StopView stop) onOpen;
  const _SavedStopsRow({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.favorites,
      builder: (context, _) {
        final stops = <StopView>[];
        for (final id in AppState.favorites.stops) {
          final s = AppState.transit.getStop(id);
          if (s != null) stops.add(s);
        }
        if (stops.isEmpty) return const SizedBox.shrink();

        return LiveClock(
          seconds: 30,
          builder: (context, now) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Your stops'),
                SizedBox(
                  height: 92,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: stops.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final s = stops[i];
                      final deps = AppState.transit.departuresAt(s.id, now, limit: 1);
                      final next = deps.isEmpty ? null : deps.first;
                      final when = next == null
                          ? null
                          : (formatCountdown(next.minutesAway, next.tomorrow) ?? formatTime(next.time));
                      return SizedBox(
                        width: 210,
                        child: AppCard(
                          margin: const EdgeInsets.only(bottom: 8),
                          onTap: () => onOpen(s),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                s.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                next == null ? 'No buses from here' : 'Bus ${next.short} · $when',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
