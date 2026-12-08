import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../data/date_plan_repository.dart';

class DatePlansScreen extends StatefulWidget {
  const DatePlansScreen({super.key, required this.plans});

  final ApiDatePlanRepository plans;

  @override
  State<DatePlansScreen> createState() => _DatePlansScreenState();
}

class _DatePlansScreenState extends State<DatePlansScreen> {
  final _title = TextEditingController();
  final _city = TextEditingController();
  final _budget = TextEditingController(text: '200000');
  final _duration = TextEditingController(text: '120');
  final _interests = TextEditingController();
  final _notes = TextEditingController();
  List<DatePlanItem> _items = const [];
  String? _editingId;
  String? _error;
  String? _disclaimer;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _city.dispose();
    _budget.dispose();
    _duration.dispose();
    _interests.dispose();
    _notes.dispose();
    super.dispose();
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

  DatePlanItem _form({String id = ''}) => DatePlanItem(
    id: id,
    title: _title.text.trim(),
    city: _city.text.trim(),
    budgetAmount: int.tryParse(_budget.text.trim()) ?? -1,
    currency: 'VND',
    durationMinutes: int.tryParse(_duration.text.trim()) ?? 0,
    interests: _interests.text.trim(),
    notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    status: 'MANUAL',
    verified: false,
  );

  Future<void> _save() async {
    try {
      final plan = _form(id: _editingId ?? '');
      if (_editingId == null) {
        await widget.plans.create(plan);
      } else {
        await widget.plans.edit(plan);
      }
      _editingId = null;
      _clear();
      await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _suggest() async {
    try {
      final draft = await widget.plans.suggest(
        city: _city.text.trim(),
        budgetAmount: int.tryParse(_budget.text.trim()) ?? -1,
        durationMinutes: int.tryParse(_duration.text.trim()) ?? 0,
        interests: _interests.text.trim(),
      );
      if (!mounted) return;
      setState(() => _disclaimer = draft.disclaimer ?? draft.suggestion);
      await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  void _clear() {
    _title.clear();
    _city.clear();
    _interests.clear();
    _notes.clear();
    _disclaimer = null;
  }

  void _edit(DatePlanItem plan) {
    _editingId = plan.id;
    _title.text = plan.title;
    _city.text = plan.city;
    _budget.text = plan.budgetAmount.toString();
    _duration.text = plan.durationMinutes.toString();
    _interests.text = plan.interests;
    _notes.text = plan.notes ?? '';
    setState(() => _disclaimer = plan.disclaimer ?? plan.suggestion);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kế hoạch hẹn')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (_error != null) Text(_error!, key: const Key('planError')),
        if (_loading) const LinearProgressIndicator(),
        TextField(key: const Key('planTitle'), controller: _title, decoration: const InputDecoration(labelText: 'Tên kế hoạch')),
        TextField(key: const Key('planCity'), controller: _city, decoration: const InputDecoration(labelText: 'Thành phố')),
        TextField(controller: _budget, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ngân sách (VND)')),
        TextField(controller: _duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Thời lượng (phút, 30–1440)')),
        TextField(controller: _interests, decoration: const InputDecoration(labelText: 'Sở thích')),
        TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Ghi chú')),
        const SizedBox(height: 12),
        FilledButton(key: const Key('savePlan'), onPressed: _save, child: Text(_editingId == null ? 'Lưu kế hoạch' : 'Lưu chỉnh sửa')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _suggest, child: const Text('Xin bản nháp gợi ý')),
        if (_disclaimer != null) ...[
          const SizedBox(height: 12),
          Text(_disclaimer!, key: const Key('planDisclaimer')),
        ],
        const SizedBox(height: 16),
        for (final plan in _items)
          ListTile(
            key: Key('plan_${plan.id}'),
            title: Text(plan.title),
            subtitle: Text('${plan.city} · ${plan.status}${plan.verified ? '' : ' · chưa kiểm chứng'}'),
            onTap: () => _edit(plan),
          ),
      ],
    ),
  );
}
