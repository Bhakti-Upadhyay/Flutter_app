import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'transit.dart';

/// Saved stops and routes. Keeps them in memory and mirrors them to the phone's storage.
class Favorites extends ChangeNotifier {
  static const _stopsKey = 'fav_stops_v1';
  static const _routesKey = 'fav_routes_v1';

  final List<String> _stops = [];
  final List<String> _routes = [];
  bool loaded = false;

  List<String> get stops => List.unmodifiable(_stops);
  List<String> get routes => List.unmodifiable(_routes);

  bool isStopSaved(String id) => _stops.contains(id);
  bool isRouteSaved(String id) => _routes.contains(id);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _stops
        ..clear()
        ..addAll(prefs.getStringList(_stopsKey) ?? <String>[]);
      _routes
        ..clear()
        ..addAll(prefs.getStringList(_routesKey) ?? <String>[]);
    } catch (_) {
      // storage unavailable: start with empty favourites
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> toggleStop(String id) => _toggle(_stops, id);
  Future<void> toggleRoute(String id) => _toggle(_routes, id);

  Future<void> _toggle(List<String> list, String id) async {
    if (list.contains(id)) {
      list.remove(id);
    } else {
      list.add(id);
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_stopsKey, _stops);
      await prefs.setStringList(_routesKey, _routes);
    } catch (_) {
      // ignore write errors: favourites still work for this session
    }
  }
}

/// Global access to the timetable and the favourites (simple, no extra packages).
class AppState {
  static late Transit transit;
  static final Favorites favorites = Favorites();

  static Future<void> init() async {
    final raw = await rootBundle.loadString('assets/transit.json');
    transit = Transit.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    await favorites.load();
  }
}
