import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/widgets/vietnamese_text_field.dart';
import '../../timeline/data/timeline_repository.dart';
import '../data/album_repository.dart';

class AlbumsScreen extends StatefulWidget {
  const AlbumsScreen({super.key, required this.albums, required this.timeline});

  final ApiAlbumRepository albums;
  final TimelineRepository timeline;

  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen> {
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _story = TextEditingController();
  List<AlbumSummary> _items = const [];
  AlbumDetail? _open;
  MemoryStoryDraft? _draft;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _story.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.albums.list();
      if (mounted) setState(() => _items = items);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    try {
      await widget.albums.create(title);
      _title.clear();
      await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _openAlbum(AlbumSummary summary) async {
    try {
      final detail = await widget.albums.detail(summary.id);
      if (!mounted) return;
      setState(() {
        _open = detail;
        _draft = null;
        _story.clear();
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _addLatest() async {
    final album = _open;
    if (album == null) return;
    try {
      final page = await widget.timeline.fetchPage(limit: 20);
      final existing = album.photos.map((photo) => photo.photoId).toSet();
      final next = page.items.map((item) => item.id).where((id) => !existing.contains(id));
      if (next.isEmpty) {
        setState(() => _error = 'Chưa có ảnh mới để thêm vào album.');
        return;
      }
      final detail = await widget.albums.addPhoto(album.id, next.first);
      if (mounted) setState(() => _open = detail);
      await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _remove(String photoId) async {
    final album = _open;
    if (album == null) return;
    try {
      final detail = await widget.albums.removePhoto(album.id, photoId);
      if (mounted) setState(() => _open = detail);
      await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _draftStory() async {
    final album = _open;
    if (album == null || album.photos.isEmpty) return;
    try {
      final draft = await widget.albums.draftStory(
        albumId: album.id,
        photoIds: album.photos.map((photo) => photo.photoId).toList(growable: false),
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      );
      if (!mounted) return;
      _story.text = draft.storyText;
      setState(() => _draft = draft);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  Future<void> _saveStory() async {
    final draft = _draft;
    if (draft == null) return;
    try {
      final saved = await widget.albums.editStory(draft.id, _story.text.trim());
      if (mounted) setState(() => _draft = saved);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final open = _open;
    return Scaffold(
      appBar: AppBar(
        title: Text(open == null ? 'Album chung' : open.title),
        leading: BackButton(
          onPressed: () {
            if (_open != null) {
              setState(() => _open = null);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_error != null) Text(_error!, key: const Key('albumError')),
          if (_loading) const LinearProgressIndicator(),
          if (open == null) ...[
            VietnameseTextField(
              key: const Key('albumTitleField'),
              controller: _title,
              decoration: const InputDecoration(labelText: 'Tên album'),
            ),
            const SizedBox(height: 12),
            FilledButton(key: const Key('createAlbum'), onPressed: _create, child: const Text('Tạo album')),
            const SizedBox(height: 16),
            for (final album in _items)
              ListTile(
                key: Key('album_${album.id}'),
                title: Text(album.title),
                subtitle: Text('${album.photoCount} ảnh'),
                onTap: () => _openAlbum(album),
              ),
          ] else ...[
            FilledButton(onPressed: _addLatest, child: const Text('Thêm ảnh mới nhất chưa có trong album')),
            for (final photo in open.photos)
              ListTile(
                title: Text(photo.photoId),
                trailing: IconButton(
                  onPressed: () => _remove(photo.photoId),
                  icon: const Icon(Icons.close),
                ),
              ),
            VietnameseTextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Ghi chú gửi kèm bản nháp'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: open.photos.isEmpty ? null : _draftStory, child: const Text('Viết kỷ niệm từ ảnh')),
            if (_draft != null) ...[
              const SizedBox(height: 12),
              const Text('Bản nháp bám ghi chú trên ảnh. Sửa cho đúng ký ức của hai bạn.'),
              VietnameseTextField(
                controller: _story,
                maxLines: 5,
                keyboardType: TextInputType.multiline,
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _saveStory, child: const Text('Lưu câu chữ đã sửa')),
            ],
          ],
        ],
      ),
    );
  }
}
