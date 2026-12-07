import 'package:flutter_test/flutter_test.dart';
import 'package:ahmedabad_bus_timetable/data/transit.dart';

/// Tiny hand-made timetable so the expected answers are easy to check by hand.
///   Bus 10:  A -> B -> C   leaves A at 10:00 and 11:00
///   Bus 20:  C -> D        leaves C at 10:30
Map<String, dynamic> sampleData() {
  Map<String, dynamic> stop(String id) => {'id': id, 'name': '$id stop', 'lat': 23.0, 'lon': 72.5};
  return {
    'agencies': [],
    'stops': {'A': stop('A'), 'B': stop('B'), 'C': stop('C'), 'D': stop('D')},
    'services': {
      'S': [true, true, true, true, true, true, true],
    },
    'routes': [
      {
        'id': 'R1',
        'agencyId': 'AMC',
        'short': '10',
        'long': 'A to C',
        'stopIds': ['A', 'B', 'C'],
        'trips': [
          {'id': 't1', 'service': 'S', 'headsign': 'C stop', 'times': [36000, 36600, 37200]},
          {'id': 't2', 'service': 'S', 'headsign': 'C stop', 'times': [39600, 40200, 40800]},
        ],
      },
      {
        'id': 'R2',
        'agencyId': 'AMC',
        'short': '20',
        'long': 'C to D',
        'stopIds': ['C', 'D'],
        'trips': [
          {'id': 't3', 'service': 'S', 'headsign': 'D stop', 'times': [37800, 38400]},
        ],
      },
    ],
  };
}

void main() {
  final transit = Transit.fromJson(sampleData());
  final nineAm = DateTime(2026, 10, 31, 9, 0);

  test('next bus at the first stop is 60 minutes away', () {
    final deps = transit.departuresAt('A', nineAm);
    expect(deps.first.short, '10');
    expect(deps.first.time, 36000);
    expect(deps.first.minutesAway, 60);
  });

  test('a bus that ends at a stop is not listed as a departure there', () {
    final deps = transit.departuresAt('C', nineAm);
    expect(deps.every((d) => d.short == '20'), true);
    expect(deps.first.time, 37800);
  });

  test('journey A to D needs one change at C', () {
    final plan = transit.planJourney('A', 'D', nineAm);
    expect(plan.direct.isEmpty, true);
    expect(plan.transfers.length, 1);
    final t = plan.transfers.first;
    expect(t.first.short, '10');
    expect(t.second.short, '20');
    expect(t.changeAtName, 'C stop');
    expect(t.waitMinutes, 10);
    expect(t.arrive, 38400);
  });

  test('direct journey A to C is found', () {
    final plan = transit.planJourney('A', 'C', nineAm);
    expect(plan.direct.first.short, '10');
    expect(plan.direct.first.stopsBetween, 2);
  });

  test('stop search matches the start of the name', () {
    expect(transit.searchStops('c st').map((s) => s.id).toList(), ['C']);
  });

  test('bus numbers sort as numbers', () {
    expect(naturalCompare('9', '10') < 0, true);
    expect(naturalCompare('65/1', '123sh') < 0, true);
  });

  test('live bus is between A and B, and reaches B in 5 minutes', () {
    final live = transit.liveBuses(DateTime(2026, 10, 31, 10, 5));
    expect(live.length, 1);
    expect(live.first.short, '10');
    expect(live.first.fromStopName, 'A stop');
    expect(live.first.toStopName, 'B stop');
    expect(live.first.toTime, 36600);
    expect(live.first.minutesToNext, 5);
  });

  test('no buses are running at 3 AM', () {
    expect(transit.liveBuses(DateTime(2026, 10, 31, 3, 0)).isEmpty, true);
  });

  test('upcoming stops of a running trip come with their times', () {
    final next = transit.upcomingStops('R1', 't1', 0, count: 2);
    expect(next.length, 2);
    expect(next.first.name, 'B stop');
    expect(next.first.time, 36600);
    expect(next.last.name, 'C stop');
    expect(next.last.time, 37200);
  });
}
