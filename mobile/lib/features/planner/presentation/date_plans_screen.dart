import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../data/date_plan_repository.dart';
import 'date_plan_editor.dart';

class DatePlansScreen extends StatefulWidget {
  const DatePlansScreen({super.key, required this.plans});

  final ApiDatePlanRepository plans;

  @override
  State<DatePlansScreen> createState() => _DatePlansScreenState();
}

class _DatePlansScreenState extends State<DatePlansScreen> {
  List<DatePlanItem> _items = const [];
  String? _error;
  bool _loading = true;
  String? _togglingId;
  String? _calendarId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<DatePlanItem> get _visible {
    final upcoming = _items.where(_isUpcoming).toList();
    upcoming.sort((left, right) {
      final start = _earliestDate(left) ?? DateTime(9999);
      final other = _earliestDate(right) ?? DateTime(9999);
      return start.compareTo(other);
    });
    return upcoming;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.plans.list();
      if (mounted) setState(() => _items = items);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toCalendar(DatePlanItem plan) async {
    if (_calendarId != null) return;
    setState(() {
      _calendarId = plan.id;
      _error = null;
    });
    try {
      final latest = await widget.plans.toCalendar(plan.id);
      if (!mounted) return;
      setState(() {
        _items = [
          for (final item in _items)
            if (item.id == latest.id) latest else item,
        ];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đưa lên lịch chung. Mở Lịch để xem.')),
      );
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _calendarId = null);
    }
  }

  Future<void> _open({DatePlanItem? plan}) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DatePlanEditor(plans: widget.plans, plan: plan),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _toggle(DatePlanItem plan, PlanStep step) async {
    if (_togglingId != null) return;
    final next = plan.copyWith(
      steps: [
        for (final item in plan.steps)
          item.id == step.id ? item.copyWith(done: !item.done) : item,
      ],
    );
    setState(() {
      _togglingId = plan.id;
      _error = null;
      _items = [for (final item in _items) if (item.id == plan.id) next else item];
    });
    try {
      final saved = await widget.plans.edit(next);
      if (!mounted) return;
      setState(() {
        _items = [for (final item in _items) if (item.id == saved.id) saved else item];
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.userMessage);
      await _load();
    } finally {
      if (mounted) setState(() => _togglingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return Scaffold(
      appBar: AppBar(title: const Text('Kế hoạch hẹn')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('createPlan'),
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: const Text('Tạo mới'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
          children: [
            const Text(
              'Hai bạn cùng xem và sửa. Buổi đã qua ngày tự ẩn. Nếu lưu trùng lúc, người sau được nhắc tải bản mới.',
              style: TextStyle(fontSize: 14, height: 1.45, color: Color(0xFF6F676C)),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, key: const Key('planError'), style: const TextStyle(color: AppColors.rose)),
              ),
            if (_loading) const LinearProgressIndicator(),
            if (!_loading && visible.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 48),
                child: Column(
                  children: [
                    Icon(Icons.event_note_outlined, size: 48, color: AppColors.rose),
                    SizedBox(height: 16),
                    Text(
                      'Chưa có kế hoạch nào',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Tạo buổi hẹn đầu tiên. Việc đã qua ngày sẽ không còn hiện ở đây.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, height: 1.45, color: Color(0xFF6F676C)),
                    ),
                  ],
                ),
              ),
            for (final plan in visible) _planCard(plan),
          ],
        ),
      ),
    );
  }

  Widget _planCard(DatePlanItem plan) {
    final steps = [...plan.steps]..sort(_compareSteps);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                key: Key('plan_${plan.id}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => _open(plan: plan),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 4, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          plan.city,
                          if (steps.isEmpty) 'Chưa có to-do',
                          if (steps.isNotEmpty) '${steps.length} việc',
                          if (plan.calendarEventId != null) 'Đã lên lịch',
                        ].join(' · '),
                        style: const TextStyle(fontSize: 13, color: Color(0xFF6F676C)),
                      ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: Key('planToCalendar_${plan.id}'),
                  onPressed: _calendarId == plan.id ? null : () => _toCalendar(plan),
                  icon: Icon(
                    plan.calendarEventId == null ? Icons.calendar_month_outlined : Icons.event_available_outlined,
                    size: 18,
                  ),
                  label: Text(plan.calendarEventId == null ? 'Đưa lên lịch chung' : 'Đã có trên lịch'),
                ),
              ),
              if (steps.isNotEmpty) const SizedBox(height: 4),
              for (final step in steps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        key: Key('planTodo_${plan.id}_${step.id}'),
                        value: step.done,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: _togglingId == plan.id ? null : (_) => _toggle(plan, step),
                      ),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _open(plan: plan),
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10, bottom: 8, right: 4),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${_displayDate(step.date)}  ${step.time}  ',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF6F676C),
                                    ),
                                  ),
                                  TextSpan(
                                    text: step.task,
                                    style: TextStyle(
                                      fontSize: 15,
                                      height: 1.3,
                                      color: AppColors.ink,
                                      decoration: step.done ? TextDecoration.lineThrough : TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isUpcoming(DatePlanItem plan) {
    final last = _latestDate(plan);
    if (last == null) return true;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return !last.isBefore(today);
  }

  static DateTime? _earliestDate(DatePlanItem plan) {
    DateTime? earliest;
    for (final step in plan.steps) {
      final date = _parseDate(step.date);
      if (date == null) continue;
      if (earliest == null || date.isBefore(earliest)) earliest = date;
    }
    return earliest;
  }

  static DateTime? _latestDate(DatePlanItem plan) {
    DateTime? latest;
    for (final step in plan.steps) {
      final date = _parseDate(step.date);
      if (date == null) continue;
      if (latest == null || date.isAfter(latest)) latest = date;
    }
    return latest;
  }

  static DateTime? _parseDate(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static int _compareSteps(PlanStep left, PlanStep right) {
    final byDate = left.date.compareTo(right.date);
    if (byDate != 0) return byDate;
    return left.time.compareTo(right.time);
  }

  static String _displayDate(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    if (parsed.year != DateTime.now().year) return '$day/$month/${parsed.year}';
    return '$day/$month';
  }
}
