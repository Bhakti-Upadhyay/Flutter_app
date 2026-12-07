import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../data/transit.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../util/format.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  StopView? _from;
  StopView? _to;

  void _swap() {
    setState(() {
      final tmp = _from;
      _from = _to;
      _to = tmp;
    });
  }

  @override
  Widget build(BuildContext context) {
    final from = _from;
    final to = _to;
    JourneyPlan? plan;
    if (from != null && to != null && from.id != to.id) {
      plan = AppState.transit.planJourney(from.id, to.id, DateTime.now());
    }

    final List<Widget> results = [];
    if (from != null && to != null && from.id == to.id) {
      results.add(const EmptyState(title: 'Choose two different stops'));
    }
    if (plan != null) {
      if (plan.direct.isNotEmpty) {
        results.add(const SectionTitle('Direct buses'));
        for (var i = 0; i < plan.direct.length; i++) {
          results.add(FadeSlideIn(index: i, child: _DirectCard(option: plan.direct[i])));
        }
      }
      if (plan.transfers.isNotEmpty) {
        results.add(const SectionTitle('With one change'));
        for (var i = 0; i < plan.transfers.length; i++) {
          results.add(FadeSlideIn(index: i, child: _TransferCard(option: plan.transfers[i])));
        }
      }
      if (plan.direct.isEmpty && plan.transfers.isEmpty) {
        results.add(const EmptyState(
          title: 'No bus found between these stops',
          hint: 'They are not connected by one bus or one change in this timetable.',
        ));
      }
    }

    return Column(
      children: [
        const ScreenHeader(
          eyebrow: 'Journey planner',
          title: 'Plan a trip',
          subtitle: 'Pick two stops to see which buses connect them.',
        ),
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(top: 16, bottom: 32),
            children: [
              AppCard(
                padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          _StopField(
                            label: 'From',
                            dot: AppColors.live,
                            stop: from,
                            onSelect: (s) => setState(() => _from = s),
                            onClear: () => setState(() => _from = null),
                          ),
                          const Divider(height: 1, color: AppColors.line),
                          _StopField(
                            label: 'To',
                            dot: AppColors.amts,
                            stop: to,
                            onSelect: (s) => setState(() => _to = s),
                            onClear: () => setState(() => _to = null),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: (from != null && to != null) ? _swap : null,
                      icon: const Icon(Icons.swap_vert_rounded),
                      color: AppColors.primary,
                      tooltip: 'Swap stops',
                    ),
                  ],
                ),
              ),
              ...results,
            ],
          ),
        ),
      ],
    );
  }
}

/// A text box that suggests stops while you type, then shows the chosen stop.
class _StopField extends StatefulWidget {
  final String label;
  final Color dot;
  final StopView? stop;
  final ValueChanged<StopView> onSelect;
  final VoidCallback onClear;

  const _StopField({
    required this.label,
    required this.dot,
    required this.stop,
    required this.onSelect,
    required this.onClear,
  });

  @override
  State<_StopField> createState() => _StopFieldState();
}

class _StopFieldState extends State<_StopField> {
  final TextEditingController _controller = TextEditingController();
  List<StopView> _suggestions = [];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _dotIcon() {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(shape: BoxShape.circle, color: widget.dot),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chosen = widget.stop;

    if (chosen != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            _dotIcon(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  Text(
                    chosen.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: widget.onClear,
              icon: const Icon(Icons.close_rounded, size: 20),
              color: AppColors.faint,
              tooltip: 'Change ${widget.label}',
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _dotIcon(),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _controller,
                autocorrect: false,
                onChanged: (v) => setState(() => _suggestions = AppState.transit.searchStops(v, limit: 5)),
                style: const TextStyle(fontSize: 16, color: AppColors.ink),
                decoration: InputDecoration(
                  hintText: '${widget.label}: type a stop name',
                  hintStyle: const TextStyle(color: AppColors.faint),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],
        ),
        for (final s in _suggestions)
          InkWell(
            onTap: () {
              widget.onSelect(s);
              _controller.clear();
              setState(() => _suggestions = []);
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 10, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Buses: ${s.routes.join(', ')}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _DirectCard extends StatelessWidget {
  final DirectOption option;
  const _DirectCard({required this.option});

  @override
  Widget build(BuildContext context) {
    final o = option;
    return AppCard(
      child: Row(
        children: [
          RouteBadge(short: o.short, agency: o.agency),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatTime(o.depart)} → ${formatTime(o.arrive)}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
                const SizedBox(height: 3),
                Text(
                  '${formatDuration((o.arrive - o.depart) / 60)} · ${o.stopsBetween} stops',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (o.tomorrow) const SmallChip(text: 'Tomorrow', color: AppColors.warn, background: Color(0xFFFFF1DC)),
        ],
      ),
    );
  }
}

class _TransferCard extends StatelessWidget {
  final TransferOption option;
  const _TransferCard({required this.option});

  Widget _leg(Leg leg) {
    return Row(
      children: [
        RouteBadge(short: leg.short, agency: leg.agency),
        const SizedBox(width: 12),
        Text(
          '${formatTime(leg.depart)} → ${formatTime(leg.arrive)}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = option;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _leg(o.first),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Row(
              children: [
                const Icon(Icons.swap_vert_rounded, size: 18, color: AppColors.warn),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Change at ${o.changeAtName} · wait ${formatDuration(o.waitMinutes)}',
                    style: const TextStyle(fontSize: 13.5, color: AppColors.warn, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          _leg(o.second),
          const SizedBox(height: 10),
          Text(
            'Total ${formatDuration((o.arrive - o.depart) / 60)}',
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
