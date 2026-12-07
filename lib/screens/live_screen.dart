import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/app_state.dart';
import '../data/transit.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../util/format.dart';
import 'route_detail_screen.dart';

/// Live map: where each running bus is right now and when it reaches its next stop.
///
/// IMPORTANT: positions are ESTIMATED from the timetable (not GPS). The bus is
/// placed on the straight line between the stop it left and the next stop.
///
/// Used in two ways:
///  - as the "Live" tab (routeId == null): all running buses
///  - from a route page (routeId set): only that route
class LiveScreen extends StatefulWidget {
  final String? routeId;
  const LiveScreen({super.key, this.routeId});

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  static final LatLng _ahmedabad = LatLng(23.0225, 72.5714);
  static const List<int> _speeds = [1, 10, 30, 60];

  final MapController _map = MapController();
  final Map<String, List<LatLng>> _pointsCache = {};

  String? _selectedTripId;
  bool _follow = false;

  // Demo clock: lets you show moving buses at any hour, and faster than real time.
  bool _simulated = false;
  DateTime _simStart = DateTime.now();
  DateTime _realStart = DateTime.now();
  int _speed = 1;

  DateTime _effective(DateTime real) {
    if (!_simulated) return real;
    final elapsedMs = real.difference(_realStart).inMilliseconds * _speed;
    return _simStart.add(Duration(milliseconds: elapsedMs));
  }

  Future<void> _pickDemoTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
      helpText: 'Pick a time to simulate',
    );
    if (picked == null || !mounted) return;
    final real = DateTime.now();
    setState(() {
      _simulated = true;
      _realStart = real;
      _simStart = DateTime(real.year, real.month, real.day, picked.hour, picked.minute);
      _speed = 1;
      _selectedTripId = null;
    });
  }

  void _setSpeed(int speed) {
    final real = DateTime.now();
    setState(() {
      _simStart = _effective(real); // continue from the current simulated time
      _realStart = real;
      _speed = speed;
    });
  }

  void _exitDemo() {
    setState(() {
      _simulated = false;
      _speed = 1;
      _selectedTripId = null;
    });
  }

  void _selectBus(LiveBus bus) {
    setState(() => _selectedTripId = bus.tripId);
    try {
      _map.move(LatLng(bus.lat, bus.lon), 14);
    } catch (_) {
      // map not ready yet: ignore
    }
  }

  List<LatLng> _points(String routeId) {
    return _pointsCache.putIfAbsent(routeId, () {
      final transit = AppState.transit;
      final info = transit.getRoute(routeId, DateTime.now());
      final pts = <LatLng>[];
      if (info != null) {
        for (final s in info.stops) {
          final st = transit.stops[s.id];
          if (st != null) pts.add(LatLng(st.lat, st.lon));
        }
      }
      return pts;
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = LiveClock(
      seconds: 1, // positions update every second
      builder: (context, realNow) => _buildBody(context, _effective(realNow)),
    );

    if (widget.routeId != null) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(body: body),
      );
    }
    return body;
  }

  Widget _buildBody(BuildContext context, DateTime now) {
    final transit = AppState.transit;
    final buses = transit.liveBuses(now, routeId: widget.routeId);
    final nowSeconds = now.hour * 3600 + now.minute * 60 + now.second;

    LiveBus? selected;
    for (final b in buses) {
      if (b.tripId == _selectedTripId) selected = b;
    }
    // on a route page with nothing selected, show the first running bus's progress
    final LiveBus? focus = selected ?? ((widget.routeId != null && buses.isNotEmpty) ? buses.first : null);

    // ---- route line and stop dots ----
    final polylines = <Polyline>[];
    final stopMarkers = <Marker>[];
    LatLng center = _ahmedabad;
    final routeToDraw = focus?.routeId ?? widget.routeId;
    if (routeToDraw != null) {
      final pts = _points(routeToDraw);
      final agency = focus?.agency ?? transit.getRoute(routeToDraw, now)?.agency ?? 'AMTS';
      final color = agencyColor(agency);
      final track = agencyTrack(agency);
      if (pts.isNotEmpty) center = pts[pts.length ~/ 2];

      if (focus != null && pts.length >= focus.fromIndex + 2) {
        final here = LatLng(focus.lat, focus.lon);
        final passed = <LatLng>[...pts.sublist(0, focus.fromIndex + 1), here];
        final ahead = <LatLng>[here, ...pts.sublist(focus.fromIndex + 1)];
        polylines.add(Polyline(points: passed, strokeWidth: 5, color: track));
        polylines.add(Polyline(points: ahead, strokeWidth: 5, color: color));
        for (var k = 0; k < pts.length; k++) {
          final isPassed = k <= focus.fromIndex;
          final isNext = k == focus.fromIndex + 1;
          final size = isNext ? 20.0 : 12.0;
          stopMarkers.add(Marker(
            point: pts[k],
            width: size,
            height: size,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isPassed ? track : Colors.white,
                border: Border.all(color: isNext ? color : (isPassed ? track : color), width: isNext ? 4 : 2.5),
              ),
            ),
          ));
        }
      } else if (pts.length >= 2) {
        polylines.add(Polyline(points: pts, strokeWidth: 5, color: color));
        for (final p in pts) {
          stopMarkers.add(Marker(
            point: p,
            width: 12,
            height: 12,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: color, width: 2.5),
              ),
            ),
          ));
        }
      }
    }

    // ---- bus markers (selected one on top) ----
    final ordered = <LiveBus>[
      ...buses.where((b) => b.tripId != _selectedTripId),
      ...buses.where((b) => b.tripId == _selectedTripId),
    ];
    final busMarkers = <Marker>[
      for (final b in ordered)
        Marker(
          point: LatLng(b.lat, b.lon),
          width: 64,
          height: 64,
          child: LiveBusMarker(
            key: ValueKey<String>(b.tripId),
            short: b.short,
            agency: b.agency,
            selected: b.tripId == _selectedTripId,
            onTap: () => _selectBus(b),
          ),
        ),
    ];

    // keep the camera on the selected bus when "Follow" is on
    if (_follow && selected != null) {
      final target = LatLng(selected.lat, selected.lon);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _map.move(target, _map.camera.zoom);
        } catch (_) {
          // map not ready: ignore
        }
      });
    }

    return Stack(
      children: [
        Positioned.fill(
          child: FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: center,
              initialZoom: widget.routeId == null ? 11.5 : 12.5,
              maxZoom: 18,
            ),
            children: [
              // OpenStreetMap tiles need no API key. The colour filter softens them
              // (less saturated) so the buses and route lines stand out.
              ColorFiltered(
                colorFilter: const ColorFilter.matrix(<double>[
                  0.528, 0.429, 0.043, 0, 0, //
                  0.128, 0.829, 0.043, 0, 0, //
                  0.128, 0.429, 0.443, 0, 0, //
                  0, 0, 0, 1, 0,
                ]),
                child: TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.ahmedabad_bus_timetable',
                ),
              ),
              PolylineLayer(polylines: polylines),
              MarkerLayer(markers: stopMarkers),
              MarkerLayer(markers: busMarkers),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: _topOverlay(context, nowSeconds, buses.length),
        ),
        _sheet(context, nowSeconds, buses, selected),
      ],
    );
  }

  // ------------------------------------------------------------ overlays

  Widget _topOverlay(BuildContext context, int nowSeconds, int count) {
    final top = MediaQuery.of(context).padding.top;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, top + 8, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            children: [
              if (widget.routeId != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _MapCircleButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
              Expanded(
                child: _FloatingCard(
                  child: Row(
                    children: [
                      PulseDot(color: _simulated ? AppColors.warn : AppColors.live, size: 8),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_simulated ? 'Demo' : 'Live'} · ${formatTime(nowSeconds)}',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink),
                            ),
                            Text(
                              '$count buses · estimated',
                              style: const TextStyle(fontSize: 12, color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PillButton(
                label: _simulated ? 'Exit demo' : 'Demo time',
                icon: _simulated ? Icons.close_rounded : Icons.fast_forward_rounded,
                on: _simulated,
                onTap: _simulated ? _exitDemo : _pickDemoTime,
              ),
            ],
          ),
          if (_simulated)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                width: double.infinity,
                child: _FloatingCard(
                  child: Row(
                    children: [
                      const Text('Speed', style: TextStyle(fontSize: 13, color: AppColors.muted)),
                      const SizedBox(width: 10),
                      for (final s in _speeds)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _SpeedChip(label: '$s×', selected: _speed == s, onTap: () => _setSpeed(s)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              '© OpenStreetMap contributors',
              style: TextStyle(fontSize: 10, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheet(BuildContext context, int nowSeconds, List<LiveBus> buses, LiveBus? selected) {
    return DraggableScrollableSheet(
      initialChildSize: 0.36,
      minChildSize: 0.14,
      maxChildSize: 0.88,
      builder: (context, controller) {
        final upcoming = selected == null
            ? <StopTime>[]
            : AppState.transit.upcomingStops(selected.routeId, selected.tripId, selected.fromIndex, count: 3);

        return Container(
          decoration: const BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 24, offset: Offset(0, -6))],
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10, bottom: 12),
                  decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              if (selected != null)
                _SelectedPanel(
                  bus: selected,
                  upcoming: upcoming,
                  nowSeconds: nowSeconds,
                  follow: _follow,
                  onFollow: () => setState(() => _follow = !_follow),
                  onClose: () => setState(() {
                    _selectedTripId = null;
                    _follow = false;
                  }),
                  onOpenRoute: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => RouteDetailScreen(routeId: selected.routeId)),
                  ),
                ),
              SectionTitle(
                buses.isEmpty
                    ? 'No buses on the road'
                    : (widget.routeId != null ? 'Buses on this route' : 'On the road now (${buses.length})'),
              ),
              if (buses.isEmpty)
                EmptyState(
                  title: 'Nothing is running at this time',
                  hint: 'Timetable buses run between ${formatTime(AppState.transit.firstServiceTime)} '
                      'and ${formatTime(AppState.transit.lastServiceTime)}. '
                      'Try the demo clock to watch them move.',
                  action: _simulated
                      ? null
                      : PillButton(
                          label: 'Try demo time',
                          icon: Icons.fast_forward_rounded,
                          on: true,
                          onTap: _pickDemoTime,
                        ),
                )
              else
                for (var i = 0; i < buses.length; i++)
                  _BusRow(
                    bus: buses[i],
                    index: i,
                    selected: buses[i].tripId == _selectedTripId,
                    nowSeconds: nowSeconds,
                    onTap: () => _selectBus(buses[i]),
                  ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- small widgets

class _FloatingCard extends StatelessWidget {
  final Widget child;
  const _FloatingCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: softShadow,
      ),
      child: child,
    );
  }
}

class _MapCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _MapCircleButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: AppColors.ink, size: 22),
        ),
      ),
    );
  }
}

class _SpeedChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SpeedChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : AppColors.muted,
          ),
        ),
      ),
    );
  }
}

/// Details of the tapped bus: progress, the next stops with times, and actions.
class _SelectedPanel extends StatelessWidget {
  final LiveBus bus;
  final List<StopTime> upcoming;
  final int nowSeconds;
  final bool follow;
  final VoidCallback onFollow;
  final VoidCallback onClose;
  final VoidCallback onOpenRoute;

  const _SelectedPanel({
    required this.bus,
    required this.upcoming,
    required this.nowSeconds,
    required this.follow,
    required this.onFollow,
    required this.onClose,
    required this.onOpenRoute,
  });

  @override
  Widget build(BuildContext context) {
    final color = agencyColor(bus.agency);
    final pct = (bus.progress * 100).round();

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RouteBadge(short: bus.short, agency: bus.agency, solid: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'To ${bus.headsign}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                    Text(
                      'Left ${bus.fromStopName} at ${formatTime(bus.fromTime)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded),
                color: AppColors.faint,
                tooltip: 'Close',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: bus.progress),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOut,
                  builder: (context, v, _) {
                    final w = v < 0 ? 0.0 : (v > 1 ? 1.0 : v);
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Stack(
                        children: [
                          Container(height: 8, color: agencyTrack(bus.agency)),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: w,
                            child: Container(height: 8, color: color),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 6),
                Text('Trip $pct% done', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 12),
                for (var i = 0; i < upcoming.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Container(
                          width: i == 0 ? 12 : 9,
                          height: i == 0 ? 12 : 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == 0 ? color : Colors.white,
                            border: Border.all(color: color, width: 2),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            upcoming[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          i == 0
                              ? '${formatTime(upcoming[i].time)} · ${_minutesText(upcoming[i].time - nowSeconds)}'
                              : formatTime(upcoming[i].time),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w600,
                            color: i == 0 ? color : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    PillButton(
                      label: follow ? 'Following' : 'Follow bus',
                      icon: Icons.my_location_rounded,
                      on: follow,
                      onTap: onFollow,
                    ),
                    const SizedBox(width: 8),
                    PillButton(label: 'Full route', icon: Icons.alt_route_rounded, onTap: onOpenRoute),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _minutesText(int seconds) {
    final m = (seconds / 60).ceil();
    return m <= 0 ? 'now' : 'in $m min';
  }
}

class _BusRow extends StatelessWidget {
  final LiveBus bus;
  final int index;
  final bool selected;
  final int nowSeconds;
  final VoidCallback onTap;

  const _BusRow({
    required this.bus,
    required this.index,
    required this.selected,
    required this.nowSeconds,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final minutes = ((bus.toTime - nowSeconds) / 60).ceil();
    return FadeSlideIn(
      index: index,
      child: AppCard(
        highlight: selected,
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            RouteBadge(short: bus.short, agency: bus.agency),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'To ${bus.headsign}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Next: ${bus.toStopName} at ${formatTime(bus.toTime)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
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
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
                if (minutes > 0) const Text('min', style: TextStyle(fontSize: 11, color: AppColors.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
