// Converts the GTFS files in data/gtfs/ into assets/transit.json, which the app
// bundles and reads offline.
//
// Run from the project root whenever you replace the GTFS files:
//   dart run tool/build_data.dart
import 'dart:convert';
import 'dart:io';

/// Splits one CSV line into cells and understands "quoted, values".
List<String> parseCsvLine(String line) {
  final cells = <String>[];
  final cur = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (inQuotes) {
      if (ch == '"' && i + 1 < line.length && line[i + 1] == '"') {
        cur.write('"');
        i++;
      } else if (ch == '"') {
        inQuotes = false;
      } else {
        cur.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      cells.add(cur.toString());
      cur.clear();
    } else {
      cur.write(ch);
    }
  }
  cells.add(cur.toString());
  return cells;
}

List<Map<String, String>> readCsv(String name) {
  final file = File('data/gtfs/$name');
  if (!file.existsSync()) return [];
  final text = file.readAsStringSync().replaceFirst('\uFEFF', '');
  final lines = text.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
  final header = parseCsvLine(lines.first).map((h) => h.trim()).toList();
  final rows = <Map<String, String>>[];
  for (final line in lines.skip(1)) {
    final cells = parseCsvLine(line);
    final row = <String, String>{};
    for (var i = 0; i < header.length; i++) {
      row[header[i]] = i < cells.length ? cells[i].trim() : '';
    }
    rows.add(row);
  }
  return rows;
}

/// "HH:MM:SS" -> seconds after midnight (GTFS allows hours >= 24).
int toSeconds(String t) {
  final p = t.split(':').map(int.parse).toList();
  return p[0] * 3600 + p[1] * 60 + (p.length > 2 ? p[2] : 0);
}

void main() {
  final agencies = readCsv('agency.txt');
  final stopsRaw = readCsv('stops.txt');
  final routesRaw = readCsv('routes.txt');
  final tripsRaw = readCsv('trips.txt');
  final stopTimesRaw = readCsv('stop_times.txt');
  final calendarRaw = readCsv('calendar.txt');

  final stops = <String, Map<String, dynamic>>{};
  for (final s in stopsRaw) {
    stops[s['stop_id']!] = {
      'id': s['stop_id'],
      'name': s['stop_name'],
      'lat': double.parse(s['stop_lat']!),
      'lon': double.parse(s['stop_lon']!),
    };
  }

  // index 0 = Sunday ... 6 = Saturday
  final services = <String, List<bool>>{};
  for (final c in calendarRaw) {
    services[c['service_id']!] = [
      c['sunday'],
      c['monday'],
      c['tuesday'],
      c['wednesday'],
      c['thursday'],
      c['friday'],
      c['saturday'],
    ].map((v) => v == '1').toList();
  }

  // group stop_times by trip, ordered by stop_sequence
  final timesByTrip = <String, List<Map<String, String>>>{};
  for (final r in stopTimesRaw) {
    timesByTrip.putIfAbsent(r['trip_id']!, () => []).add(r);
  }
  for (final rows in timesByTrip.values) {
    rows.sort((a, b) => int.parse(a['stop_sequence']!).compareTo(int.parse(b['stop_sequence']!)));
  }

  // each route keeps the stop list of its first trip; only trips with the same stops are kept
  final routes = <Map<String, dynamic>>[];
  final routeById = <String, Map<String, dynamic>>{};
  for (final r in routesRaw) {
    final route = <String, dynamic>{
      'id': r['route_id'],
      'agencyId': r['agency_id'],
      'short': r['route_short_name'],
      'long': r['route_long_name'],
      'stopIds': <String>[],
      'trips': <Map<String, dynamic>>[],
    };
    routes.add(route);
    routeById[r['route_id']!] = route;
  }

  var skipped = 0;
  for (final t in tripsRaw) {
    final route = routeById[t['route_id']];
    final rows = timesByTrip[t['trip_id']];
    if (route == null || rows == null || rows.length < 2) {
      skipped++;
      continue;
    }
    final stopIds = route['stopIds'] as List<String>;
    if (stopIds.isEmpty) stopIds.addAll(rows.map((r) => r['stop_id']!));

    var same = rows.length == stopIds.length;
    if (same) {
      for (var i = 0; i < rows.length; i++) {
        if (rows[i]['stop_id'] != stopIds[i]) {
          same = false;
          break;
        }
      }
    }
    if (!same) {
      skipped++;
      continue;
    }
    (route['trips'] as List<Map<String, dynamic>>).add({
      'id': t['trip_id'],
      'service': t['service_id'],
      'headsign': t['trip_headsign'],
      'times': rows.map((r) => toSeconds(r['arrival_time']!)).toList(),
    });
  }

  for (final r in routes) {
    (r['trips'] as List<Map<String, dynamic>>)
        .sort((a, b) => (a['times'] as List<int>).first.compareTo((b['times'] as List<int>).first));
  }
  final usable = routes.where((r) => (r['trips'] as List).isNotEmpty).toList();

  final output = {
    'agencies': agencies
        .map((a) => {
              'id': a['agency_id'],
              'name': a['agency_name'],
              'phone': a['agency_phone'],
              'url': a['agency_url'],
            })
        .toList(),
    'stops': stops,
    'services': services,
    'routes': usable,
  };

  File('assets/transit.json').writeAsStringSync(jsonEncode(output));
  final tripCount = usable.fold<int>(0, (n, r) => n + (r['trips'] as List).length);
  stdout.writeln('Wrote assets/transit.json');
  stdout.writeln('${stops.length} stops, ${usable.length} routes, $tripCount trips ($skipped skipped)');
}
