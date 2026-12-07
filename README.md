# Ahmedabad Bus Timetable (Flutter / Dart)

An offline Flutter app that shows bus timings, routes and stops for Ahmedabad (AMTS and BRTS),
built from your GTFS dataset (24 routes, 261 stops, 161 trips).

## Features

| Tab | What it does |
| --- | --- |
| **Stops** | Search a stop by name, or tap "Show stops near me" (GPS). A stop shows the next buses with live countdowns. |
| **Routes** | All routes, filter by AMTS / BRTS, search by number or place. Pick a departure to see the time at every stop. |
| **Live** | Full-screen map with an animated bus icon for every running bus. Tap a bus to see its route drawn (travelled part faded, remaining part solid), a progress bar, and the next stops with times. A draggable sheet lists all buses. "Follow bus" keeps the camera on it. "Demo time" runs a simulated clock at 1x, 10x, 30x or 60x so you can show moving buses at any hour. |
| **Plan** | Choose "From" and "To". Shows direct buses first, then options with one change. |
| **Saved** | Save daily stops and routes (stored on the phone). Shows the next bus for each saved stop. |

## Set up and run in VS Code

1. **Install Flutter** (https://docs.flutter.dev/get-started/install) and in VS Code install the
   **Flutter** extension (it also installs the Dart extension). In a terminal run `flutter doctor`
   and fix anything it marks with an X.
2. **Open this folder** in VS Code (`File > Open Folder`).
3. In the VS Code terminal run, once:

   ```bash
   flutter create . --project-name ahmedabad_bus_timetable --platforms=android,ios,web
   ```

   This generates the `android/`, `ios/` and `web/` folders that a Flutter project needs.
   It keeps your existing `lib/`, `pubspec.yaml` and `assets/`. If it generated `test/widget_test.dart`,
   delete that file (it belongs to the default counter app).
4. **Allow location** (needed for "Show stops near me"):
   - Android: open `android/app/src/main/AndroidManifest.xml` and add these two lines
     just above the `<application ...>` tag:
     ```xml
     <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
     <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
     ```
   - iPhone: open `ios/Runner/Info.plist` and add inside the main `<dict>`:
     ```xml
     <key>NSLocationWhenInUseUsageDescription</key>
     <string>Used to show bus stops near you.</string>
     ```
5. **Internet for the map** (the Live tab downloads OpenStreetMap tiles): debug builds already have it.
   For a release build add this line next to the other permissions in
   `android/app/src/main/AndroidManifest.xml`:
   ```xml
   <uses-permission android:name="android.permission.INTERNET"/>
   ```
6. Install packages and run:

   ```bash
   flutter pub get
   flutter run
   ```

   Pick a device in the VS Code status bar first: a USB-connected Android phone (turn on
   Developer options > USB debugging), an Android emulator, or **Chrome** (`flutter run -d chrome`)
   if you just want to see it quickly.

Run the unit tests with `flutter test`.

## Design and animations

- **Look:** calm light background, deep-navy gradient headers with rounded corners, soft shadows, rounded cards,
  and one colour per agency (AMTS red, BRTS green). All colours live in `lib/ui/theme.dart`.
- **Bus icon:** drawn in code (`BusIcon` in `lib/ui/widgets.dart`, a `CustomPainter`), so it is sharp at any size and
  takes the agency colour. It is used on map markers, the route page and empty screens.
- **Animations:** cards fade and slide in one after another; cards shrink slightly when pressed; the filter control
  glides between options; countdown numbers cross-fade when they change; live buses and the "next stop" dot pulse;
  the trip progress bar fills smoothly; screens slide in and out.
- **Live map:** `lib/screens/live_screen.dart`. The map uses OpenStreetMap tiles, which need no API key. A soft
  colour filter makes the map quieter so the buses stand out. OpenStreetMap's free servers are meant for light use
  (a student project is fine); an app with many users should use its own tile provider with a key.
  Do not use CARTO's free tile URLs: they now return "API KEY REQUIRED".

## Using a different dataset

1. Replace the `.txt` files in `data/gtfs/` (needs `agency, stops, routes, trips, stop_times, calendar`).
2. From the project root run: `dart run tool/build_data.dart` (rewrites `assets/transit.json`).
3. Restart the app.

## Project structure

```
lib/main.dart                     app start + bottom navigation (5 tabs)
lib/data/transit.dart             models + timetable engine (search, next buses, trip planner)
lib/data/app_state.dart           loads the JSON, saves favourites (shared_preferences)
lib/ui/theme.dart                 colours and theme
lib/ui/widgets.dart               BusIcon, RouteBadge, header, cards, animations, live marker, ...
lib/screens/                      home, stop_detail, routes, route_detail, live, plan, saved
lib/util/format.dart              time / distance formatting
assets/transit.json               compact timetable bundled in the app
data/gtfs/                        your original GTFS files
tool/build_data.dart              GTFS .txt -> assets/transit.json
test/transit_test.dart            unit tests for the engine
```

Packages used: `shared_preferences` (favourites), `geolocator` (GPS), `url_launcher` (open Google Maps),
`flutter_map` + `latlong2` (map, no API key needed).

## How it works (for your viva)

- **Data model (from GTFS):** Stop, Route (ordered stops), Trip (one bus run with a time at every
  stop), Calendar (weekdays a service runs). `tool/build_data.dart` joins `stop_times.txt` into each
  route so the app reads one small JSON file.
- **Next buses at a stop:** find every route passing the stop, take each trip's time there, keep the
  ones after now, sort, show the countdown. Buses that end at the stop are skipped. After the last bus,
  tomorrow's first buses are shown.
- **Trip planner:** *direct* = a route that visits "From" before "To". *One change* = ride route A to a
  shared stop, then the first route B leaving at least 3 minutes after arrival that reaches the
  destination; the best option per route pair is kept.
- **Live bus position (`liveBuses`):** a trip is "running" when the time is between its first and last
  stop time. Find the two stops the bus is between, then place it on the straight line between them in
  proportion to the time passed (linear interpolation). This is an **estimate from the timetable, not GPS**,
  so it shows where the bus *should* be if it runs on time. The screen says so, and refreshes every 10 seconds.
  "Demo time" shifts the clock so you can show moving buses at any hour (the timetable only runs about 5 AM to 11 PM).
- **Nearest stops:** Haversine distance from the GPS position.
- **Offline-first:** the timetable ships inside the app; only favourites use device storage.

## Ideas to extend it

**Real** live bus positions: passengers share their GPS from the bus and the app reads it from Firebase
(crowdsourced), or read an official GTFS-Realtime feed if the operator ever publishes one. The `LiveBus`
model already has latitude and longitude, so only the data source changes. Also: local notification before a
saved bus, fare calculator, an admin panel to upload new timetables.

## Dataset note

`feed_info.txt` lists the publisher as "BLRTransit" although the agencies and stops are Ahmedabad's,
so treat it as a sample feed. The same schedule applies to every day of the week.
