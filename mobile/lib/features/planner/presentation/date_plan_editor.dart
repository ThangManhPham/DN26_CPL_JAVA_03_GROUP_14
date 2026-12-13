import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/vietnamese_text_field.dart';
import '../data/date_plan_repository.dart';
import 'place_pin_map.dart';
import 'plan_labeled_field.dart';

class DatePlanEditor extends StatefulWidget {
  const DatePlanEditor({super.key, required this.plans, this.plan});

  final ApiDatePlanRepository plans;
  final DatePlanItem? plan;

  @override
  State<DatePlanEditor> createState() => _DatePlanEditorState();
}

class _DatePlanEditorState extends State<DatePlanEditor> {
  final _title = TextEditingController();
  final _city = TextEditingController();
  final _interests = TextEditingController();
  final _placeQuery = TextEditingController();
  final Map<String, TextEditingController> _taskCtrls = {};
  List<PlanStep> _steps = [];
  String? _editingId;
  String? _calendarEventId;
  int _version = 0;
  String? _error;
  String? _suggestion;
  bool _saving = false;
  bool _suggesting = false;
  bool _conflict = false;
  bool _searching = false;
  int? _placePickStep;
  List<MapPlace> _places = const [];
  double _mapLat = 16.0471;
  double _mapLon = 108.2062;
  String? _placeIntentLabel;

  bool get _isNew => _editingId == null;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    if (plan != null) _apply(plan);
  }

  @override
  void dispose() {
    _title.dispose();
    _city.dispose();
    _interests.dispose();
    _placeQuery.dispose();
    _disposeTaskCtrls();
    super.dispose();
  }

  void _apply(DatePlanItem plan) {
    _editingId = plan.id;
    _calendarEventId = plan.calendarEventId;
    _version = plan.version;
    _title.text = plan.title;
    _city.text = plan.city;
    _interests.text = plan.interests;
    _suggestion = plan.suggestion;
    _steps = List<PlanStep>.from(plan.steps);
    _syncTaskCtrls(_steps);
    _placePickStep = null;
    _conflict = false;
  }

  TextEditingController _ctrlFor(PlanStep step) =>
      _taskCtrls.putIfAbsent(step.id, () => TextEditingController(text: step.task));

  void _syncTaskCtrls(List<PlanStep> steps) {
    final ids = steps.map((step) => step.id).toSet();
    final unused = _taskCtrls.keys.where((id) => !ids.contains(id)).toList();
    for (final id in unused) {
      _taskCtrls.remove(id)?.dispose();
    }
    for (final step in steps) {
      final existing = _taskCtrls[step.id];
      if (existing == null) {
        _taskCtrls[step.id] = TextEditingController(text: step.task);
      } else if (existing.text != step.task) {
        existing.text = step.task;
      }
    }
  }

  void _disposeTaskCtrls() {
    for (final controller in _taskCtrls.values) {
      controller.dispose();
    }
    _taskCtrls.clear();
  }

  DatePlanItem _form() => DatePlanItem(
    id: _editingId ?? '',
    title: _title.text.trim(),
    city: _city.text.trim(),
    budgetAmount: 0,
    currency: 'VND',
    durationMinutes: 120,
    interests: _interests.text.trim(),
    status: 'MANUAL',
    verified: false,
    version: _version,
    steps: [
      for (final step in _steps)
        if (_ctrlFor(step).text.trim().isNotEmpty) step.copyWith(task: _ctrlFor(step).text.trim()),
    ],
  );

  Future<void> _save() async {
    if (_saving || _conflict) return;
    final plan = _form();
    if (plan.title.isEmpty || plan.city.isEmpty) {
      setState(() => _error = 'Nhập tên kế hoạch và thành phố.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_isNew) {
        await widget.plans.create(plan);
      } else {
        await widget.plans.edit(plan);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _conflict = error.code == 'PLAN_CONFLICT';
        _error = error.userMessage;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reload() async {
    if (_editingId == null || _saving) return;
    setState(() => _saving = true);
    try {
      final latest = await widget.plans.get(_editingId!);
      if (!mounted) return;
      setState(() {
        _apply(latest);
        _error = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (_editingId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa kế hoạch?'),
        content: const Text('To-do và quán đã gắn sẽ mất. Không hoàn tác được.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Giữ lại')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.plans.delete(_editingId!);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _toCalendar() async {
    if (_editingId == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final latest = await widget.plans.toCalendar(_editingId!);
      if (!mounted) return;
      setState(() {
        _calendarEventId = latest.calendarEventId;
        _version = latest.version;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đưa lên lịch chung. Mở Lịch để xem.')),
      );
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _suggest() async {
    if (_suggesting) return;
    if (_city.text.trim().isEmpty) {
      setState(() => _error = 'Nhập thành phố trước khi gợi ý.');
      return;
    }
    setState(() {
      _suggesting = true;
      _error = null;
    });
    try {
      final draft = await widget.plans.suggest(
        city: _city.text.trim(),
        durationMinutes: 120,
        interests: _interests.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _error = null;
        _suggestion = draft.suggestion;
        if (_title.text.trim().isEmpty) _title.text = draft.title;
        if (draft.steps.isNotEmpty) {
          _steps = List<PlanStep>.from(draft.steps);
          _syncTaskCtrls(_steps);
        }
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _suggesting = false);
    }
  }

  Future<void> _searchPlaces({int? forStep, bool fromSearchBox = false}) async {
    final city = _city.text.trim();
    if (city.isEmpty) {
      setState(() => _error = 'Nhập thành phố trước khi tìm quán.');
      return;
    }
    final stepNeed = forStep != null && forStep >= 0 && forStep < _steps.length
        ? _ctrlFor(_steps[forStep]).text.trim()
        : '';
    if (!fromSearchBox && forStep != null && stepNeed.isEmpty) {
      setState(() => _error = 'Ghi việc cần làm rồi mới tìm quán.');
      return;
    }
    final typed = _placeQuery.text.trim();
    if (fromSearchBox && typed.isEmpty) {
      setState(() => _error = 'Nhập tên quán hoặc việc cần tìm.');
      return;
    }
    if (!fromSearchBox && typed.isEmpty && stepNeed.isNotEmpty) {
      _placeQuery.text = stepNeed;
    }
    setState(() {
      _searching = true;
      _placePickStep = forStep ?? _placePickStep;
      _error = null;
    });
    try {
      final result = fromSearchBox
          ? await widget.plans.searchPlaces(city, query: typed)
          : await widget.plans.searchPlaces(city, need: stepNeed.isEmpty ? null : stepNeed);
      if (!mounted) return;
      final lookingFor = fromSearchBox ? typed : stepNeed;
      setState(() {
        _places = result.items;
        _mapLat = result.centerLat;
        _mapLon = result.centerLon;
        _placeIntentLabel = result.intentLabel;
        if (result.items.isEmpty) {
          _error = lookingFor.isEmpty
              ? 'Không thấy quán quanh thành phố này.'
              : 'Không thấy chỗ phù hợp “$lookingFor” quanh thành phố này. Thử tên quán khác ở ô tìm.';
        }
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _assignPlace(MapPlace place) {
    final index = _placePickStep;
    if (index == null || index < 0 || index >= _steps.length) {
      setState(() => _error = 'Chọn một việc trong to-do rồi mới gắn quán.');
      return;
    }
    setState(() {
      _steps[index] = _steps[index].copyWith(
        placeName: place.name,
        address: place.address,
        lat: place.lat,
        lon: place.lon,
      );
      _error = null;
    });
  }

  void _addStep() {
    if (_steps.length >= 12) {
      setState(() => _error = 'Tối đa 12 việc trong một buổi hẹn.');
      return;
    }
    final nextHour = _steps.isEmpty
        ? 18
        : (int.tryParse(_steps.last.time.split(':').first) ?? 18) + 1;
    setState(() {
      _steps = [
        ..._steps,
        PlanStep(
          id: 'local-${DateTime.now().microsecondsSinceEpoch}',
          date: _steps.isEmpty ? _isoDate(DateTime.now()) : _steps.last.date,
          time: '${(nextHour % 24).toString().padLeft(2, '0')}:00',
          task: '',
        ),
      ];
    });
  }

  Future<void> _pickDate(int index) async {
    final parsed = DateTime.tryParse(_steps[index].date) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => _steps[index] = _steps[index].copyWith(date: _isoDate(picked)));
  }

  Future<void> _pickTime(int index) async {
    final parts = _steps[index].time.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 18,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    setState(() {
      _steps[index] = _steps[index].copyWith(
        time:
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
      );
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_isNew ? 'Tạo kế hoạch' : 'Sửa kế hoạch'),
      actions: [
        if (!_isNew)
          IconButton(
            key: const Key('deletePlan'),
            tooltip: 'Xóa kế hoạch',
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline),
          ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              key: const Key('planError'),
              style: const TextStyle(color: AppColors.rose, height: 1.4),
            ),
          ),
        if (_conflict)
          TextButton(
            key: const Key('reloadConflictedPlan'),
            onPressed: _saving ? null : _reload,
            child: const Text('Tải bản mới (thay nội dung đang nhập)'),
          ),
        PlanLabeledField(
          label: 'Tên kế hoạch',
          controller: _title,
          hint: 'Ví dụ: Chiều phố cổ',
          fieldKey: const Key('planTitle'),
        ),
        PlanLabeledField(
          label: 'Thành phố',
          controller: _city,
          hint: 'Hà Nội, Đà Nẵng…',
          fieldKey: const Key('planCity'),
        ),
        PlanLabeledField(
          label: 'Sở thích / ngân sách / thời gian',
          controller: _interests,
          hint: 'Starbucks, bida, hồ Gươm — hoặc: 2 triệu, rảnh 2 ngày, thích ăn uống',
          maxLines: 3,
        ),
        const SizedBox(height: 8),
        const Text(
          'To-do buổi hẹn',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
        ),
        const SizedBox(height: 4),
        const Text(
          'Mỗi việc: ngày · giờ · làm gì · quán.',
          style: TextStyle(fontSize: 13, color: Color(0xFF6F676C)),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _steps.length; i++) _stepCard(i),
        OutlinedButton.icon(
          key: const Key('addPlanStep'),
          onPressed: _addStep,
          icon: const Icon(Icons.add_task),
          label: const Text('Thêm việc vào to-do'),
        ),
        if (_placePickStep != null) ...[
          const SizedBox(height: 16),
          Text(
            'Chọn ${_placeIntentLabel ?? 'quán'} cho việc ${_placePickStep! + 1}. Kéo bản đồ hoặc tìm quán khác.',
            style: const TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF6F676C)),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: VietnameseTextField(
                  key: const Key('placeSearch'),
                  controller: _placeQuery,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _searchPlaces(forStep: _placePickStep, fromSearchBox: true),
                  decoration: const InputDecoration(
                    hintText: 'Tìm quán khác, ví dụ: bida Cầu Giấy',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('placeSearchSubmit'),
                onPressed: _searching ? null : () => _searchPlaces(forStep: _placePickStep, fromSearchBox: true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(64, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: Text(_searching ? '…' : 'Tìm'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PlacePinMap(
            places: _places,
            selectedIds: {
              for (final step in _steps)
                if (step.lat != null && step.lon != null)
                  for (final place in _places)
                    if ((place.lat - step.lat!).abs() < 0.00001 &&
                        (place.lon - step.lon!).abs() < 0.00001)
                      place.id,
            },
            onToggle: _assignPlace,
            centerLat: _mapLat,
            centerLon: _mapLon,
            searchQuery: _placeQuery.text,
            city: _city.text,
          ),
          if (_places.isEmpty && !_searching)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Chưa có quán trong danh sách. Gõ tên quán ở ô tìm.',
                style: TextStyle(fontSize: 13, color: Color(0xFF6F676C)),
              ),
            ),
          for (final place in _places)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.place_outlined),
              title: Text('${place.name} · ${place.kind}'),
              subtitle: Text(place.address ?? ''),
              onTap: () => _assignPlace(place),
            ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('savePlan'),
          onPressed: _saving || _conflict ? null : _save,
          child: Text(_saving ? 'Đang lưu…' : _isNew ? 'Lưu kế hoạch' : 'Lưu chỉnh sửa'),
        ),
        if (!_isNew) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('planToCalendar'),
            onPressed: _saving ? null : _toCalendar,
            icon: Icon(_calendarEventId == null ? Icons.calendar_month_outlined : Icons.event_available_outlined),
            label: Text(_calendarEventId == null ? 'Đưa lên lịch chung' : 'Đã có trên lịch chung'),
          ),
        ],
        const SizedBox(height: 12),
        FilledButton.tonal(
          onPressed: _suggesting ? null : _suggest,
          child: Text(_suggesting ? 'Đang gợi ý và tìm quán…' : 'Gợi ý AI theo sở thích'),
        ),
        if (_suggestion != null) ...[
          const SizedBox(height: 12),
          Text(_suggestion!, key: const Key('planSuggestion'), style: const TextStyle(height: 1.45)),
        ],
      ],
    ),
  );

  Widget _stepCard(int index) {
    final step = _steps[index];
    final picking = _placePickStep == index;
    return Card(
      key: Key('planStep_$index'),
      margin: const EdgeInsets.only(bottom: 12),
      color: picking ? AppColors.softRose : Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Checkbox(
                  value: step.done,
                  onChanged: (value) => setState(() {
                    _steps[index] = step.copyWith(done: value ?? false);
                  }),
                ),
                TextButton(
                  onPressed: () => _pickDate(index),
                  child: Text(_displayDate(step.date)),
                ),
                TextButton(
                  onPressed: () => _pickTime(index),
                  child: Text(step.time),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Xóa việc',
                  onPressed: () => setState(() {
                    final removed = _steps[index];
                    _taskCtrls.remove(removed.id)?.dispose();
                    _steps = [..._steps]..removeAt(index);
                    if (_placePickStep == index) _placePickStep = null;
                  }),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Text(
              'Việc cần làm',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.ink),
            ),
            const SizedBox(height: 6),
            VietnameseTextField(
              key: ValueKey('planStepTask_${step.id}'),
              controller: _ctrlFor(step),
              decoration: const InputDecoration(
                hintText: 'Bida, bánh mì, cà phê…',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
            const SizedBox(height: 8),
            if (step.placeName != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.storefront_outlined),
                title: Text(step.placeName!),
                subtitle: Text(step.address ?? 'Đã gắn toạ độ quán'),
                trailing: IconButton(
                  tooltip: 'Bỏ quán',
                  onPressed: () => setState(() {
                    _steps[index] = step.copyWith(clearPlace: true);
                  }),
                  icon: const Icon(Icons.link_off),
                ),
              )
            else
              const Text(
                'Chưa chọn quán cho khung giờ này.',
                style: TextStyle(fontSize: 13, color: Color(0xFF6F676C)),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _searching ? null : () => _searchPlaces(forStep: index),
                icon: const Icon(Icons.map_outlined),
                label: Text(_searching && picking
                    ? 'Đang tìm quán…'
                    : picking
                        ? 'Đang chọn quán…'
                        : 'Tìm quán theo việc này'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static String _displayDate(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/'
        '${parsed.year}';
  }
}
