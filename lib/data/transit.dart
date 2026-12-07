import 'dart:math' as math;

/// Timetable engine. Pure Dart (no Flutter), so it is easy to test and explain.
///
/// All times are "seconds after midnight" of the service day. A departure that
/// belongs to tomorrow gets +86400 so lists sort correctly.

const int _day = 86400;
const int _minTransferSeconds = 3 * 60; // minimum time needed to change buses

// ---------------------------------------------------------------- models

class Stop {
  final String id;
  final String name;
  final double lat;
  final double lon;
  const Stop({required this.id, required this.name, required this.lat, required this.lon});
}

class Trip {
  final String id;
  final String service;
  final String headsign;
  final List<int> times; // time at each stop of the route, in order
  const Trip({required this.id, required this.service, required this.headsign, required this.times});
}

class RouteInfo {
  final String id;
  final String agencyId;
  final String short;
  final String long;
  final List<String> stopIds;
  final List<Trip> trips;
  const RouteInfo({
    required this.id,
    required this.agencyId,
    required this.short,
    required this.long,
    required this.stopIds,
    required this.trips,
  });

  String get agency {
    if (agencyId == 'AJL') return 'BRTS';
    if (agencyId == 'GTSL') return 'Gandhinagar';
    return 'AMTS';
  }
}

/// A stop as shown in lists: name plus the bus numbers that serve it.
class StopView {
  final String id;
  final String name;
  final double lat;
  final double lon;
  final List<String> routes;
  final int? meters; // only set for "nearest stops"
  const StopView({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    required this.routes,
    this.meters,
  });
}

class RouteSummary {
  final String id;
  final String short;
  final String long;
  final String agency;
  final int stopCount;
  final int tripCount;
  final int firstBus;
  final int lastBus;
  const RouteSummary({
    required this.id,
    required this.short,
    required this.long,
    required this.agency,
    required this.stopCount,
    required this.tripCount,
    required this.firstBus,
    required this.lastBus,
  });
}

class RouteStop {
  final String id;
  final String name;
  final int pos;
  const RouteStop({required this.id, required this.name, required this.pos});
}

class RouteDetail {
  final String id;
  final String short;
  final String long;
  final String agency;
  final List<RouteStop> stops;
  final List<Trip> trips; // only trips that run today
  final int nextTripIndex; // -1 = no more buses today
  const RouteDetail({
    required this.id,
    required this.short,
    required this.long,
    required this.agency,
    required this.stops,
    required this.trips,
    required this.nextTripIndex,
  });
}

class Departure {
  final String routeId;
  final String short;
  final String agency;
  final String tripId;
  final String headsign;
  final int time;
  final int minutesAway;
  final bool tomorrow;
  const Departure({
    required this.routeId,
    required this.short,
    required this.agency,
    required this.tripId,
    required this.headsign,
    required this.time,
    required this.minutesAway,
    required this.tomorrow,
  });
}

class DirectOption {
  final String routeId;
  final String short;
  final String agency;
  final int depart;
  final int arrive;
  final int stopsBetween;
  final bool tomorrow;
  const DirectOption({
    required this.routeId,
    required this.short,
    required this.agency,
    required this.depart,
    required this.arrive,
    required this.stopsBetween,
    required this.tomorrow,
  });
}

class Leg {
  final String routeId;
  final String short;
  final String agency;
  final int depart;
  final int arrive;
  const Leg({
    required this.routeId,
    required this.short,
    required this.agency,
    required this.depart,
    required this.arrive,
  });
}

class TransferOption {
  final Leg first;
  final Leg second;
  final String changeAtName;
  final int waitMinutes;
  const TransferOption({
    required this.first,
    required this.second,
    required this.changeAtName,
    required this.waitMinutes,
  });
  int get depart => first.depart;
  int get arrive => second.arrive;
}

class JourneyPlan {
  final List<DirectOption> direct;
  final List<TransferOption> transfers;
  const JourneyPlan({required this.direct, required this.transfers});
}

class LiveBus {
  final String routeId;
  final String short;
  final String agency;
  final String tripId;
  final String headsign;
  final double lat; // estimated position (straight line between two stops)
  final double lon;
  final String fromStopName; // last stop passed
  final String toStopName; // next stop
  final int fromTime; // when the bus left the last stop
  final int toTime; // when it reaches the next stop
  final int minutesToNext;
  final double progress; // 0..1 along the whole trip
  final int fromIndex; // position (in the route's stop list) of the stop just passed
  const LiveBus({
    required this.routeId,
    required this.short,
    required this.agency,
    required this.tripId,
    required this.headsign,
    required this.lat,
    required this.lon,
    required this.fromStopName,
    required this.toStopName,
    required this.fromTime,
    required this.toTime,
    required this.minutesToNext,
    required this.progress,
    required this.fromIndex,
  });
}

/// A stop together with the time a bus reaches it.
class StopTime {
  final String id;
  final String name;
  final int time;
  const StopTime({required this.id, required this.name, required this.time});
}

class _Entry {
  final RouteInfo route;
  final int pos;
  const _Entry(this.route, this.pos);
}

/// Sorts "9" before "10" and "65/1" before "123sh" (numbers compare as numbers).
int naturalCompare(String a, String b) {
  final re = RegExp(r'(\d+)|(\D+)');
  final isNumber = RegExp(r'^\d+$');
  final ta = re.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
  final tb = re.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();
  final n = math.min(ta.length, tb.length);
  for (var i = 0; i < n; i++) {
    int c;
    if (isNumber.hasMatch(ta[i]) && isNumber.hasMatch(tb[i])) {
      c = int.parse(ta[i]).compareTo(int.parse(tb[i]));
    } else {
      c = ta[i].compareTo(tb[i]);
    }
    if (c != 0) return c;
  }
  return ta.length.compareTo(tb.length);
}

// ---------------------------------------------------------------- engine

class Transit {
  final Map<String, Stop> stops;
  final Map<String, List<bool>> services; // index 0 = Sunday ... 6 = Saturday
  final List<RouteInfo> routes;
  final Map<String, RouteInfo> _routeById = {};
  final Map<String, List<_Entry>> _stopIndex = {}; // stopId -> where it appears

  Transit.fromJson(Map<String, dynamic> json)
      : stops = _parseStops(json),
        services = _parseServices(json),
        routes = _parseRoutes(json) {
    for (final route in routes) {
      _routeById[route.id] = route;
      for (var pos = 0; pos < route.stopIds.length; pos++) {
        _stopIndex.putIfAbsent(route.stopIds[pos], () => <_Entry>[]).add(_Entry(route, pos));
      }
    }
  }

  static Map<String, Stop> _parseStops(Map<String, dynamic> json) {
    final raw = json['stops'] as Map<String, dynamic>;
    final result = <String, Stop>{};
    raw.forEach((id, value) {
      final s = value as Map<String, dynamic>;
      result[id] = Stop(
        id: id,
        name: s['name'] as String,
        lat: (s['lat'] as num).toDouble(),
        lon: (s['lon'] as num).toDouble(),
      );
    });
    return result;
  }

  static Map<String, List<bool>> _parseServices(Map<String, dynamic> json) {
    final raw = json['services'] as Map<String, dynamic>;
    final result = <String, List<bool>>{};
    raw.forEach((id, value) {
      result[id] = (value as List).map((e) => e as bool).toList();
    });
    return result;
  }

  static List<RouteInfo> _parseRoutes(Map<String, dynamic> json) {
    final raw = json['routes'] as List;
    return raw.map((item) {
      final r = item as Map<String, dynamic>;
      final trips = (r['trips'] as List).map((t) {
        final m = t as Map<String, dynamic>;
        return Trip(
          id: m['id'] as String,
          service: m['service'] as String,
          headsign: (m['headsign'] ?? '') as String,
          times: (m['times'] as List).map((e) => (e as num).toInt()).toList(),
        );
      }).toList();
      return RouteInfo(
        id: r['id'] as String,
        agencyId: r['agencyId'] as String,
        short: r['short'] as String,
        long: r['long'] as String,
        stopIds: (r['stopIds'] as List).map((e) => e as String).toList(),
        trips: trips,
      );
    }).toList();
  }

  // ---------- helpers ----------

  int _secondsNow(DateTime d) => d.hour * 3600 + d.minute * 60 + d.second;

  /// Does this trip run on the given calendar day?
  bool _runsOn(Trip trip, DateTime date) {
    final week = services[trip.service];
    if (week == null) return true;
    return week[date.weekday % 7]; // Dart: Mon=1..Sun=7, so Sunday % 7 = 0
  }

  DateTime _nextDay(DateTime d) => DateTime(d.year, d.month, d.day + 1);

  String stopName(String id) => stops[id]?.name ?? id;

  double _haversineMeters(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371000.0;
    double rad(double x) => x * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLon = rad(lon2 - lon1);
    final sinLat = math.sin(dLat / 2);
    final sinLon = math.sin(dLon / 2);
    final a = sinLat * sinLat + math.cos(rad(lat1)) * math.cos(rad(lat2)) * sinLon * sinLon;
    return 2 * r * math.asin(math.sqrt(a));
  }

  StopView _decorate(Stop s, {int? meters}) {
    final shorts = <String>[];
    for (final e in _stopIndex[s.id] ?? <_Entry>[]) {
      if (!shorts.contains(e.route.short)) shorts.add(e.route.short);
    }
    return StopView(id: s.id, name: s.name, lat: s.lat, lon: s.lon, routes: shorts, meters: meters);
  }

  Iterable<Stop> get _servedStops => stops.values.where((s) => _stopIndex.containsKey(s.id));

  // ---------- public API ----------

  int get stopCount => stops.length;
  int get routeCount => routes.length;
  int get tripCount => routes.fold(0, (sum, r) => sum + r.trips.length);

  /// All routes sorted by bus number, for the Routes screen.
  List<RouteSummary> listRoutes() {
    final list = routes
        .map((r) => RouteSummary(
              id: r.id,
              short: r.short,
              long: r.long,
              agency: r.agency,
              stopCount: r.stopIds.length,
              tripCount: r.trips.length,
              firstBus: r.trips.first.times.first,
              lastBus: r.trips.last.times.first,
            ))
        .toList();
    list.sort((a, b) => naturalCompare(a.short, b.short));
    return list;
  }

  /// Ordered stops and the day's departures for one route.
  RouteDetail? getRoute(String routeId, DateTime date) {
    final route = _routeById[routeId];
    if (route == null) return null;
    final trips = route.trips.where((t) => _runsOn(t, date)).toList();
    final now = _secondsNow(date);
    final nextIdx = trips.indexWhere((t) => t.times.first >= now);
    return RouteDetail(
      id: route.id,
      short: route.short,
      long: route.long,
      agency: route.agency,
      stops: [
        for (var i = 0; i < route.stopIds.length; i++)
          RouteStop(id: route.stopIds[i], name: stopName(route.stopIds[i]), pos: i),
      ],
      trips: trips,
      nextTripIndex: nextIdx,
    );
  }

  /// Find stops by name (case-insensitive, matches any part of the name).
  List<StopView> searchStops(String query, {int limit = 25}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    final starts = <Stop>[];
    final contains = <Stop>[];
    for (final s in _servedStops) {
      final n = s.name.toLowerCase();
      if (n.startsWith(q)) {
        starts.add(s);
      } else if (n.contains(q)) {
        contains.add(s);
      }
    }
    return [...starts, ...contains].take(limit).map((s) => _decorate(s)).toList();
  }

  StopView? getStop(String id) {
    final s = stops[id];
    return s == null ? null : _decorate(s);
  }

  /// Closest stops to a GPS position.
  List<StopView> nearestStops(double lat, double lon, {int limit = 5}) {
    final list = _servedStops
        .map((s) => _decorate(s, meters: _haversineMeters(lat, lon, s.lat, s.lon).round()))
        .toList();
    list.sort((a, b) => a.meters!.compareTo(b.meters!));
    return list.take(limit).toList();
  }

  /// Stops served by the most different bus numbers (shown on the home screen).
  List<StopView> busiestStops({int limit = 6}) {
    final list = _servedStops.map((s) => _decorate(s)).toList();
    list.sort((a, b) {
      final c = b.routes.length.compareTo(a.routes.length);
      return c != 0 ? c : a.name.compareTo(b.name);
    });
    return list.take(limit).toList();
  }

  /// Upcoming buses at one stop. Buses that END at this stop are skipped.
  /// If today's buses are finished, the first buses of tomorrow are shown.
  List<Departure> departuresAt(String stopId, DateTime date, {int limit = 20}) {
    final entries = _stopIndex[stopId] ?? <_Entry>[];
    final now = _secondsNow(date);
    final result = <Departure>[];

    void collect(DateTime day, int offset, int minTime) {
      for (final e in entries) {
        final route = e.route;
        if (e.pos == route.stopIds.length - 1) continue; // terminus: bus doesn't depart
        for (final trip in route.trips) {
          if (!_runsOn(trip, day)) continue;
          final t = trip.times[e.pos];
          if (t < minTime) continue;
          final away = ((t + offset - now) / 60).round();
          result.add(Departure(
            routeId: route.id,
            short: route.short,
            agency: route.agency,
            tripId: trip.id,
            headsign: trip.headsign.isNotEmpty ? trip.headsign : stopName(route.stopIds.last),
            time: t + offset,
            minutesAway: away < 0 ? 0 : away,
            tomorrow: offset > 0,
          ));
        }
      }
    }

    collect(date, 0, now);
    if (result.length < limit) collect(_nextDay(date), _day, 0);

    result.sort((a, b) => a.time.compareTo(b.time));
    return result.take(limit).toList();
  }

  /// First and last time any bus of the timetable is on the road (seconds).
  int get firstServiceTime =>
      routes.map((r) => r.trips.first.times.first).reduce((a, b) => a < b ? a : b);
  int get lastServiceTime =>
      routes.map((r) => r.trips.last.times.last).reduce((a, b) => a > b ? a : b);

  /// Where every running bus should be at [date], worked out from the timetable.
  ///
  /// A trip is "running" when the time is between its first and last stop time.
  /// The bus is placed on the straight line between the stop it just left and the
  /// next stop, in proportion to the time passed. This is an ESTIMATE, not GPS.
  List<LiveBus> liveBuses(DateTime date, {String? routeId}) {
    final now = _secondsNow(date);
    final result = <LiveBus>[];
    for (final route in routes) {
      if (routeId != null && route.id != routeId) continue;
      for (final trip in route.trips) {
        if (!_runsOn(trip, date)) continue;
        final times = trip.times;
        if (times.length < 2 || now < times.first || now > times.last) continue;

        // find i so that times[i] <= now <= times[i + 1]
        var i = 0;
        while (i < times.length - 2 && times[i + 1] <= now) {
          i++;
        }
        final a = stops[route.stopIds[i]];
        final b = stops[route.stopIds[i + 1]];
        if (a == null || b == null) continue;

        final span = times[i + 1] - times[i];
        final f = span <= 0 ? 0.0 : math.min(1.0, math.max(0.0, (now - times[i]) / span));
        final total = times.last - times.first;

        result.add(LiveBus(
          routeId: route.id,
          short: route.short,
          agency: route.agency,
          tripId: trip.id,
          headsign: trip.headsign.isNotEmpty ? trip.headsign : stopName(route.stopIds.last),
          lat: a.lat + (b.lat - a.lat) * f,
          lon: a.lon + (b.lon - a.lon) * f,
          fromStopName: a.name,
          toStopName: b.name,
          fromTime: times[i],
          toTime: times[i + 1],
          minutesToNext: ((times[i + 1] - now) / 60).ceil(),
          progress: total <= 0 ? 0.0 : (now - times.first) / total,
          fromIndex: i,
        ));
      }
    }
    result.sort((x, y) {
      final c = naturalCompare(x.short, y.short);
      return c != 0 ? c : x.fromTime.compareTo(y.fromTime);
    });
    return result;
  }

  /// The next [count] stops of a running trip after position [fromIndex], with times.
  List<StopTime> upcomingStops(String routeId, String tripId, int fromIndex, {int count = 3}) {
    final route = _routeById[routeId];
    if (route == null) return [];
    final trip = route.trips.where((t) => t.id == tripId).firstOrNull;
    if (trip == null) return [];
    final result = <StopTime>[];
    for (var k = fromIndex + 1; k < route.stopIds.length && result.length < count; k++) {
      result.add(StopTime(id: route.stopIds[k], name: stopName(route.stopIds[k]), time: trip.times[k]));
    }
    return result;
  }

  /// Journey planner: direct buses first, then buses with ONE change.
  JourneyPlan planJourney(String fromId, String toId, DateTime date) {
    final now = _secondsNow(date);
    final fromEntries = _stopIndex[fromId] ?? <_Entry>[];
    final toEntries = _stopIndex[toId] ?? <_Entry>[];

    // --- direct: same route, "from" comes before "to" ---
    final direct = <DirectOption>[];

    void addDirect(DateTime day, int offset, int minTime) {
      for (final a in fromEntries) {
        for (final b in toEntries) {
          if (a.route.id != b.route.id || b.pos <= a.pos) continue;
          for (final trip in a.route.trips) {
            if (!_runsOn(trip, day)) continue;
            if (trip.times[a.pos] < minTime) continue;
            direct.add(DirectOption(
              routeId: a.route.id,
              short: a.route.short,
              agency: a.route.agency,
              depart: trip.times[a.pos] + offset,
              arrive: trip.times[b.pos] + offset,
              stopsBetween: b.pos - a.pos,
              tomorrow: offset > 0,
            ));
          }
        }
      }
    }

    addDirect(date, 0, now);
    if (direct.length < 3) addDirect(_nextDay(date), _day, 0);
    direct.sort((a, b) => a.depart.compareTo(b.depart));

    // --- one change: ride route A to a shared stop, then route B to the destination ---
    final bestByPair = <String, TransferOption>{};
    final todayDirect = direct.where((d) => !d.tomorrow).length;

    if (todayDirect < 3) {
      for (final a in fromEntries) {
        final routeA = a.route;
        for (var k = a.pos + 1; k < routeA.stopIds.length; k++) {
          final midId = routeA.stopIds[k];
          if (midId == toId) continue;
          for (final bEntry in _stopIndex[midId] ?? <_Entry>[]) {
            final routeB = bEntry.route;
            // skip the same bus number (UP/DOWN of one route): not a real change
            if (routeB.id == routeA.id || routeB.short == routeA.short) continue;
            final m = bEntry.pos;
            for (final dest in toEntries) {
              if (dest.route.id != routeB.id || dest.pos <= m) continue;
              final j = dest.pos;

              // first bus of A that leaves at/after now (today only)
              final tripA = routeA.trips
                  .where((t) => _runsOn(t, date) && t.times[a.pos] >= now)
                  .firstOrNull;
              if (tripA == null) continue;
              final arriveMid = tripA.times[k];

              // first bus of B that leaves the change stop after we arrive
              final tripB = routeB.trips
                  .where((t) => _runsOn(t, date) && t.times[m] >= arriveMid + _minTransferSeconds)
                  .firstOrNull;
              if (tripB == null) continue;

              final option = TransferOption(
                first: Leg(
                  routeId: routeA.id,
                  short: routeA.short,
                  agency: routeA.agency,
                  depart: tripA.times[a.pos],
                  arrive: arriveMid,
                ),
                second: Leg(
                  routeId: routeB.id,
                  short: routeB.short,
                  agency: routeB.agency,
                  depart: tripB.times[m],
                  arrive: tripB.times[j],
                ),
                changeAtName: stopName(midId),
                waitMinutes: ((tripB.times[m] - arriveMid) / 60).round(),
              );

              // keep the best option per (route A, route B) pair
              final key = '${routeA.id}>${routeB.id}';
              final old = bestByPair[key];
              if (old == null || option.arrive < old.arrive) bestByPair[key] = option;
            }
          }
        }
      }
    }

    final transfers = bestByPair.values.toList()..sort((a, b) => a.arrive.compareTo(b.arrive));
    return JourneyPlan(
      direct: direct.take(12).toList(),
      transfers: transfers.take(4).toList(),
    );
  }
}
