import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../timeline/data/timeline_models.dart';
import '../../timeline/data/timeline_repository.dart';
import '../data/moments_repository.dart';

class OnThisDayScreen extends StatefulWidget {
  const OnThisDayScreen({super.key, required this.moments, required this.timeline});

  final ApiMomentsRepository moments;
  final TimelineRepository timeline;

  @override
  State<OnThisDayScreen> createState() => _OnThisDayScreenState();
}

class _OnThisDayScreenState extends State<OnThisDayScreen> {
  List<PhotoItem>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.moments.onThisDay();
      if (mounted) setState(() => _items = items);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: const Text('Hôm nay năm xưa')),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (_error != null) Text(_error!),
                if (items.isEmpty)
                  const Text('Chưa có ảnh nào của đúng ngày này ở những năm trước.'),
                for (final photo in items)
                  ListTile(
                    title: Text(photo.note?.isNotEmpty == true ? photo.note! : 'Một khoảnh khắc'),
                    subtitle: Text(formatLocalDateTime(photo.createdAt)),
                  ),
              ],
            ),
    );
  }
}

class SealedMessagesScreen extends StatefulWidget {
  const SealedMessagesScreen({super.key, required this.moments, required this.timeline});

  final ApiMomentsRepository moments;
  final TimelineRepository timeline;

  @override
  State<SealedMessagesScreen> createState() => _SealedMessagesScreenState();
}

class _SealedMessagesScreenState extends State<SealedMessagesScreen> {
  final _body = TextEditingController();
  DateTime? _openOn;
  bool _attachLatest = false;
  List<SealedNote> _items = const [];
  String? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.moments.sealedMessages();
      if (mounted) setState(() => _items = items);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _create() async {
    final openOn = _openOn;
    if (openOn == null || _body.text.trim().isEmpty) return;
    try {
      String? photoId;
      if (_attachLatest) {
        final page = await widget.timeline.fetchPage(limit: 1);
        if (page.items.isEmpty) {
          setState(() => _error = 'Chưa có ảnh để gắn vào phong thư.');
          return;
        }
        photoId = page.items.first.id;
      }
      await widget.moments.createSealed(body: _body.text.trim(), openOn: openOn, photoId: photoId);
      _body.clear();
      setState(() {
        _openOn = null;
        _attachLatest = false;
        _error = null;
      });
      await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lời nhắn khóa ngày')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (_error != null) Text(_error!),
        TextField(
          key: const Key('capsuleBody'),
          controller: _body,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Lời nhắn'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              firstDate: DateTime.now().add(const Duration(days: 1)),
              lastDate: DateTime.now().add(const Duration(days: 3650)),
              initialDate: DateTime.now().add(const Duration(days: 1)),
            );
            if (picked != null) setState(() => _openOn = picked);
          },
          child: Text(_openOn == null
              ? 'Chọn ngày mở'
              : 'Mở ngày ${_openOn!.day}/${_openOn!.month}/${_openOn!.year}'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Gắn ảnh mới nhất'),
          value: _attachLatest,
          onChanged: (value) => setState(() => _attachLatest = value),
        ),
        FilledButton(onPressed: _create, child: const Text('Khóa lời nhắn')),
        const SizedBox(height: 24),
        for (final note in _items)
          ListTile(
            key: Key('capsule_${note.id}'),
            leading: Icon(note.sealed ? Icons.lock_outline : Icons.mail_outline),
            title: Text(note.sealed ? 'Phong thư đang khóa' : (note.body ?? '')),
            subtitle: Text(note.sealed
                ? 'Mở ngày ${note.openOn.day}/${note.openOn.month}/${note.openOn.year}'
                : '${note.authorDisplayName} · đã mở'),
          ),
      ],
    ),
  );
}
