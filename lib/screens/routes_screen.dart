import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../data/transit.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../util/format.dart';
import 'route_detail_screen.dart';

class RoutesScreen extends StatefulWidget {
  const RoutesScreen({super.key});

  @override
  State<RoutesScreen> createState() => _RoutesScreenState();
}

class _RoutesScreenState extends State<RoutesScreen> {
  static const _filters = ['All', 'AMTS', 'BRTS'];
  String _query = '';
  int _filterIndex = 0;
  late final List<RouteSummary> _all = AppState.transit.listRoutes();

  List<RouteSummary> get _visible {
    final q = _query.trim().toLowerCase();
    final filter = _filters[_filterIndex];
    return _all.where((r) {
      final agencyOk = filter == 'All' || r.agency == filter;
      final textOk = q.isEmpty || r.short.toLowerCase().contains(q) || r.long.toLowerCase().contains(q);
      return agencyOk && textOk;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final routes = _visible;
    return Column(
      children: [
        ScreenHeader(
          eyebrow: '${_all.length} routes',
          title: 'Routes',
          subtitle: 'Tap a route to see every stop and timing.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SearchBox(hint: 'Bus number or place', onChanged: (v) => setState(() => _query = v)),
              const SizedBox(height: 14),
              SegmentedTabs(
                labels: _filters,
                index: _filterIndex,
                onChanged: (i) => setState(() => _filterIndex = i),
              ),
            ],
          ),
        ),
        Expanded(
          child: routes.isEmpty
              ? const SingleChildScrollView(
                  child: EmptyState(title: 'No route matches', hint: 'Try another number or place name.'),
                )
              : ListView.builder(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(top: 14, bottom: 28),
                  itemCount: routes.length,
                  itemBuilder: (context, i) {
                    final r = routes[i];
                    return FadeSlideIn(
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
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 14,
                                    runSpacing: 4,
                                    children: [
                                      MetaText(icon: Icons.pin_drop_outlined, text: '${r.stopCount} stops'),
                                      MetaText(
                                        icon: Icons.schedule_rounded,
                                        text: '${formatTime(r.firstBus)} - ${formatTime(r.lastBus)}',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: AppColors.faint),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
