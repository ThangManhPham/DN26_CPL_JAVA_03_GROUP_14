import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/vietnamese_text_field.dart';
import '../../timeline/data/timeline_models.dart';
import '../../timeline/data/timeline_repository.dart';
import '../../timeline/presentation/photo_detail_screen.dart';
import '../../timeline/presentation/timeline_screen.dart' show PhotoImageView;
import '../data/moments_repository.dart';

class MomentsScreen extends StatefulWidget {
  const MomentsScreen({
    super.key,
    required this.moments,
    required this.timeline,
    required this.userId,
    this.initialTab = 0,
  });

  final MomentsRepository moments;
  final TimelineRepository timeline;
  final String userId;
  final int initialTab;

  @override
  State<MomentsScreen> createState() => _MomentsScreenState();
}

class _MomentsScreenState extends State<MomentsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, 1),
  );
  final _images = <String, Future<Uint8List>>{};

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<Uint8List> _image(String path) =>
      _images.putIfAbsent(path, () => widget.timeline.fetchImage(path));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Kỷ niệm'),
      bottom: TabBar(
        key: const Key('momentsTabs'),
        controller: _tabs,
        labelColor: AppColors.rose,
        unselectedLabelColor: const Color(0xFF6F676C),
        indicatorColor: AppColors.rose,
        tabs: const [
          Tab(key: Key('tabOnThisDay'), text: 'Năm xưa'),
          Tab(key: Key('tabCapsules'), text: 'Phong thư'),
        ],
      ),
    ),
    body: TabBarView(
      controller: _tabs,
      children: [
        _OnThisDayTab(
          moments: widget.moments,
          timeline: widget.timeline,
          userId: widget.userId,
          imageOf: _image,
        ),
        _CapsulesTab(
          moments: widget.moments,
          timeline: widget.timeline,
          imageOf: _image,
        ),
      ],
    ),
  );
}

class _OnThisDayTab extends StatefulWidget {
  const _OnThisDayTab({
    required this.moments,
    required this.timeline,
    required this.userId,
    required this.imageOf,
  });

  final MomentsRepository moments;
  final TimelineRepository timeline;
  final String userId;
  final Future<Uint8List> Function(String path) imageOf;

  @override
  State<_OnThisDayTab> createState() => _OnThisDayTabState();
}

class _OnThisDayTabState extends State<_OnThisDayTab> {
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
    if (items == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final groups = _groupByYear(items);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          Text(
            'Những tấm ảnh đúng ngày này, những năm trước.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF6F676C)),
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
            const _EmptyCard(
              key: Key('onThisDayEmpty'),
              icon: Icons.photo_outlined,
              title: 'Chưa có ảnh năm xưa',
              body: 'Hôm nay chưa có kỷ niệm từ những năm trước. Gửi ảnh hôm nay — sang năm hai bạn sẽ thấy lại ở đây.',
            )
          else
            for (final group in groups) ...[
              Padding(
                key: Key('onThisDayYear_${group.year}'),
                padding: const EdgeInsets.only(bottom: 8, top: 8),
                child: Text(
                  group.label,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ),
              for (final photo in group.photos)
                _MemoryPhotoCard(
                  photo: photo,
                  imageFuture: widget.imageOf(photo.imagePath),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PhotoDetailScreen(
                        repository: widget.timeline,
                        photo: photo,
                        currentUserId: widget.userId,
                      ),
                    ),
                  ),
                ),
            ],
        ],
      ),
    );
  }
}

class _YearGroup {
  const _YearGroup({required this.year, required this.photos});
  final int year;
  final List<PhotoItem> photos;

  String get label {
    final ago = DateTime.now().year - year;
    if (ago <= 1) return '1 năm trước';
    return '$ago năm trước · $year';
  }
}

List<_YearGroup> _groupByYear(List<PhotoItem> items) {
  final map = <int, List<PhotoItem>>{};
  for (final photo in items) {
    map.putIfAbsent(photo.createdAt.toLocal().year, () => []).add(photo);
  }
  final years = map.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final year in years) _YearGroup(year: year, photos: map[year]!)];
}

class _MemoryPhotoCard extends StatelessWidget {
  const _MemoryPhotoCard({
    required this.photo,
    required this.imageFuture,
    required this.onTap,
  });

  final PhotoItem photo;
  final Future<Uint8List> imageFuture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final note = photo.note?.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('onThisDayPhoto_${photo.id}'),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: PhotoImageView(imageFuture: imageFuture),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (note != null && note.isNotEmpty) ? note : 'Một khoảnh khắc',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${photo.senderDisplayName} · ${formatLocalDateTime(photo.createdAt)}',
                      style: const TextStyle(fontSize: 13, color: Color(0xFF6F676C)),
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
}

class _CapsulesTab extends StatefulWidget {
  const _CapsulesTab({
    required this.moments,
    required this.timeline,
    required this.imageOf,
  });

  final MomentsRepository moments;
  final TimelineRepository timeline;
  final Future<Uint8List> Function(String path) imageOf;

  @override
  State<_CapsulesTab> createState() => _CapsulesTabState();
}

class _CapsulesTabState extends State<_CapsulesTab> {
  final _body = TextEditingController();
  DateTime? _openOn;
  PhotoItem? _attached;
  List<SealedNote> _items = const [];
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final items = await widget.moments.sealedMessages();
      if (mounted) setState(() => _items = items);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final page = await widget.timeline.fetchPage(limit: 24);
      if (!mounted) return;
      if (page.items.isEmpty) {
        setState(() => _error = 'Chưa có ảnh trên timeline để gắn vào phong thư.');
        return;
      }
      final picked = await showModalBottomSheet<PhotoItem>(
        context: context,
        showDragHandle: true,
        builder: (context) => _PhotoPickerSheet(
          photos: page.items,
          imageOf: widget.imageOf,
        ),
      );
      if (picked != null && mounted) setState(() => _attached = picked);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _create() async {
    final openOn = _openOn;
    if (openOn == null || _body.text.trim().isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.moments.createSealed(
        body: _body.text.trim(),
        openOn: openOn,
        photoId: _attached?.id,
      );
      _body.clear();
      if (!mounted) return;
      setState(() {
        _openOn = null;
        _attached = null;
      });
      await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openNote(SealedNote note) async {
    if (note.sealed) {
      final days = calendarDaysUntil(note.openOn);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Phong thư còn khóa'),
          content: Text(
            days <= 1
                ? 'Ngày mai mới mở được lời nhắn này.'
                : 'Còn $days ngày nữa hai bạn mới đọc được.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng')),
          ],
        ),
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CapsuleRevealScreen(
          note: note,
          imageFuture: note.imagePath == null ? null : widget.imageOf(note.imagePath!),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
    children: [
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      VietnameseTextField(
        key: const Key('capsuleBody'),
        controller: _body,
        keyboardType: TextInputType.multiline,
        maxLength: 500,
        maxLines: 3,
        decoration: const InputDecoration(labelText: 'Lời nhắn cho ngày mở'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        key: const Key('capsuleOpenDate'),
        onPressed: () async {
          final picked = await showDatePicker(
            context: context,
            firstDate: DateTime.now().add(const Duration(days: 1)),
            lastDate: DateTime.now().add(const Duration(days: 3650)),
            initialDate: DateTime.now().add(const Duration(days: 1)),
          );
          if (picked != null) setState(() => _openOn = picked);
        },
        child: Text(
          _openOn == null
              ? 'Chọn ngày mở'
              : 'Mở ngày ${_openOn!.day}/${_openOn!.month}/${_openOn!.year}',
        ),
      ),
      const SizedBox(height: 8),
      if (_attached == null)
        OutlinedButton.icon(
          key: const Key('capsulePickPhoto'),
          onPressed: _pickPhoto,
          icon: const Icon(Icons.photo_outlined),
          label: const Text('Chọn ảnh từ timeline'),
        )
      else
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 48,
              height: 48,
              child: PhotoImageView(imageFuture: widget.imageOf(_attached!.imagePath)),
            ),
          ),
          title: Text(_attached!.note?.isNotEmpty == true ? _attached!.note! : 'Ảnh đã chọn'),
          trailing: IconButton(
            key: const Key('capsuleClearPhoto'),
            onPressed: () => setState(() => _attached = null),
            icon: const Icon(Icons.close),
          ),
        ),
      const SizedBox(height: 8),
      FilledButton(
        key: const Key('capsuleLock'),
        onPressed: _saving ? null : _create,
        child: Text(_saving ? 'Đang khóa…' : 'Khóa lời nhắn'),
      ),
      const SizedBox(height: 24),
      if (_items.isEmpty)
        const _EmptyCard(
          key: Key('capsuleEmpty'),
          icon: Icons.mail_outline,
          title: 'Chưa có phong thư',
          body: 'Viết một lời nhắn, chọn ngày mở, khóa lại. Đến ngày đó phong thư tự mở cho cả hai.',
        )
      else
        for (final note in _items)
          _CapsuleCard(note: note, onTap: () => _openNote(note)),
    ],
  );
}

class _CapsuleCard extends StatelessWidget {
  const _CapsuleCard({required this.note, required this.onTap});

  final SealedNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final days = calendarDaysUntil(note.openOn);
    final subtitle = note.sealed
        ? (days <= 1 ? 'Mở ngày mai' : 'Còn $days ngày nữa mới mở')
        : (days == 0 ? 'Mở hôm nay' : 'Đã mở · ${note.authorDisplayName}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: note.sealed ? AppColors.softRose : Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: Key('capsule_${note.id}'),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                Icon(
                  note.sealed ? Icons.lock_outline : Icons.mail_outline,
                  color: AppColors.rose,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        note.sealed ? 'Phong thư đang khóa' : (note.body ?? 'Phong thư đã mở'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.3),
                      ),
                      const SizedBox(height: 4),
                      Text(subtitle, style: const TextStyle(fontSize: 13, color: Color(0xFF6F676C))),
                      if (note.hasPhoto)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text('Có ảnh đính kèm', style: TextStyle(fontSize: 12, color: AppColors.rose)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoPickerSheet extends StatelessWidget {
  const _PhotoPickerSheet({required this.photos, required this.imageOf});

  final List<PhotoItem> photos;
  final Future<Uint8List> Function(String path) imageOf;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Chọn ảnh gắn vào phong thư', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 12),
          SizedBox(
            height: 280,
            child: GridView.builder(
              itemCount: photos.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemBuilder: (context, index) {
                final photo = photos[index];
                return InkWell(
                  key: Key('capsulePick_${photo.id}'),
                  onTap: () => Navigator.pop(context, photo),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: PhotoImageView(imageFuture: imageOf(photo.imagePath)),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class CapsuleRevealScreen extends StatefulWidget {
  const CapsuleRevealScreen({super.key, required this.note, this.imageFuture});

  final SealedNote note;
  final Future<Uint8List>? imageFuture;

  @override
  State<CapsuleRevealScreen> createState() => _CapsuleRevealScreenState();
}

class _CapsuleRevealScreenState extends State<CapsuleRevealScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final note = widget.note;
    return Scaffold(
      backgroundColor: AppColors.softRose,
      appBar: AppBar(
        backgroundColor: AppColors.softRose,
        title: const Text('Phong thư'),
      ),
      body: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) {
          final t = _anim.value;
          final envelope = t < 0.45 ? (t / 0.45) : 1.0;
          final letter = t < 0.45 ? 0.0 : ((t - 0.45) / 0.55).clamp(0.0, 1.0);
          return ListView(
            key: const Key('capsuleReveal'),
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
            children: [
              Opacity(
                opacity: (1 - letter).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.85 + envelope * 0.15,
                  child: const Icon(Icons.mail, size: 88, color: AppColors.rose),
                ),
              ),
              if (t < 0.5)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.only(top: 8, bottom: 24),
                    child: Text('Đang mở phong thư…', style: TextStyle(color: Color(0xFF6F676C))),
                  ),
                ),
              Opacity(
                opacity: letter,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Từ ${note.authorDisplayName}',
                      style: const TextStyle(fontSize: 14, color: Color(0xFF6F676C)),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        note.body ?? '',
                        key: const Key('capsuleRevealBody'),
                        style: const TextStyle(fontSize: 18, height: 1.45, fontWeight: FontWeight.w500),
                      ),
                    ),
                    if (widget.imageFuture != null) ...[
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: AspectRatio(
                          aspectRatio: 4 / 3,
                          child: PhotoImageView(imageFuture: widget.imageFuture!),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        Icon(icon, size: 40, color: AppColors.rose),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(body, textAlign: TextAlign.center, style: const TextStyle(height: 1.45, color: Color(0xFF6F676C))),
      ],
    ),
  );
}
