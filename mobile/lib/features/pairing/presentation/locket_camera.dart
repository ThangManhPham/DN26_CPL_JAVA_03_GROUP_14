import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image/image.dart' as im;
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/state/photo_feed_bus.dart';
import '../../../data/photo_repository.dart';
import '../../../ios_widget_bridge.dart';
import '../../chat/data/chat_repository.dart';
import '../../chat/data/chat_seen.dart';
import '../../timeline/data/timeline_models.dart';
import '../../timeline/data/timeline_repository.dart';
import '../../timeline/presentation/reaction_bar.dart';

String? _imageKind(Uint8List bytes) {
  if (bytes.length >= 3 && bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 137 &&
      bytes[1] == 80 &&
      bytes[2] == 78 &&
      bytes[3] == 71) {
    return 'image/png';
  }
  return null;
}

class LocketCamera extends StatefulWidget {
  const LocketCamera({
    super.key,
    required this.photos,
    required this.timeline,
    required this.token,
    required this.userId,
    required this.partnerName,
    required this.onOpenMenu,
    this.chat,
    this.onOpenChat,
  });

  final PhotoRepository photos;
  final TimelineRepository timeline;
  final String token;
  final String userId;
  final String partnerName;
  final VoidCallback onOpenMenu;
  final ApiChatRepository? chat;
  final Future<void> Function()? onOpenChat;

  @override
  State<LocketCamera> createState() => _LocketCameraState();
}

class _LocketCameraState extends State<LocketCamera> {
  CameraController? _camera;
  final _note = TextEditingController();
  final _comment = TextEditingController();
  final _commentFocus = FocusNode();
  Uint8List? _captured;
  String _mime = 'image/jpeg';
  final List<PhotoItem> _history = [];
  final Map<String, Uint8List> _bytes = {};
  final Set<String> _loading = {};
  final Set<String> _seen = {};
  final FlutterSecureStorage _seenStore = const FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
  bool _seenReady = false;
  String? _error;
  bool _busy = false;
  bool _widgetSynced = false;
  final List<ChatMessage> _unreadChat = [];
  bool _finger = false;
  bool _reactBusy = false;
  bool _commentBusy = false;
  bool _commentOpen = false;
  String? _commentError;
  int _index = 0;
  double _shift = 0;
  double _lastY = 0;
  Timer? _poll;
  Timer? _chatPoll;
  Timer? _scrollSnap;

  @override
  void initState() {
    super.initState();
    _openRearCamera();
    _loadHistory();
    _loadChat();
    _poll = Timer.periodic(const Duration(seconds: 20), (_) => _loadHistory());
    _chatPoll = Timer.periodic(const Duration(seconds: 4), (_) => _loadChat());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _chatPoll?.cancel();
    _scrollSnap?.cancel();
    _note.dispose();
    _comment.dispose();
    _commentFocus.dispose();
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _openRearCamera() async {
    try {
      final cameras = await availableCameras();
      if (!mounted || cameras.isEmpty) return;
      final back = cameras.where((camera) => camera.lensDirection == CameraLensDirection.back);
      final chosen = back.isEmpty ? cameras.first : back.first;
      final controller = CameraController(chosen, ResolutionPreset.high, enableAudio: false);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _camera = controller);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không mở được camera sau.');
    }
  }

  int get _unseenCount => _history
      .where((photo) => photo.senderId != widget.userId && !_seen.contains(photo.id))
      .length;

  Future<void> _readSeen() async {
    if (_seenReady) return;
    _seenReady = true;
    try {
      final raw = await _seenStore.read(key: 'ourspace.seenPhotos.${widget.userId}');
      _seen.addAll((raw ?? '').split(',').where((id) => id.isNotEmpty));
    } catch (_) {}
  }

  Future<void> _loadChat() async {
    final chat = widget.chat;
    if (chat == null) return;
    try {
      final items = await chat.list();
      final seen = await readSeenChat(widget.userId);
      final unread = items
          .where((message) => message.senderId != widget.userId && !seen.contains(message.id))
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _unreadChat
          ..clear()
          ..addAll(unread);
      });
    } catch (_) {}
  }

  Future<void> _openChat() async {
    final open = widget.onOpenChat;
    if (open == null) return;
    await open();
    await _loadChat();
  }

  Future<void> _markSeen(String? id) async {
    if (id == null || !_seen.add(id)) return;
    try {
      await _seenStore.write(key: 'ourspace.seenPhotos.${widget.userId}', value: _seen.join(','));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _loadHistory() async {
    try {
      await _readSeen();
      final photos = <PhotoItem>[];
      String? cursor;
      for (var page = 0; page < 10; page++) {
        final result = await widget.timeline.fetchPage(cursor: cursor, limit: 30);
        photos.addAll(result.items);
        cursor = result.nextCursor;
        if (cursor == null || cursor.isEmpty) break;
      }
      if (!mounted) return;
      final currentId = _index > 0 && _index - 1 < _history.length ? _history[_index - 1].id : null;
      setState(() {
        _history
          ..clear()
          ..addAll(photos);
        if (currentId != null) {
          final found = _history.indexWhere((photo) => photo.id == currentId);
          _index = found < 0 ? 0 : found + 1;
        } else if (_index > _history.length) {
          _index = _history.length;
        }
      });
      _prefetch(_index);
    } catch (_) {}
  }

  PhotoItem? _photoAt(int index) {
    final photoIndex = index - 1;
    if (photoIndex < 0 || photoIndex >= _history.length) return null;
    return _history[photoIndex];
  }

  void _prefetch(int index) {
    for (final page in [index, index + 1, index - 1]) {
      final photo = _photoAt(page);
      if (photo != null) _ensure(photo);
    }
    final shown = _photoAt(index);
    if (shown != null && shown.senderId != widget.userId) _markSeen(shown.id);
  }

  Future<void> _ensure(PhotoItem photo) async {
    if (_bytes.containsKey(photo.id) || !_loading.add(photo.id)) return;
    try {
      final bytes = await widget.photos.image(
        widget.token,
        SharedPhoto(
          id: photo.id,
          senderId: photo.senderId,
          createdAt: photo.createdAt,
          imagePath: photo.imagePath,
          note: photo.note,
        ),
      );
      if (!mounted) return;
      setState(() => _bytes[photo.id] = bytes);
      if (!_widgetSynced && _history.isNotEmpty && photo.id == _history.first.id) {
        _widgetSynced = true;
        await IosWidgetBridge.showPhoto(bytes, note: photo.note);
      }
    } catch (_) {
    } finally {
      _loading.remove(photo.id);
    }
  }

  Future<void> _shutter() async {
    final camera = _camera;
    if (_busy || camera == null || !camera.value.isInitialized) return;
    try {
      final shot = await camera.takePicture();
      await _usePhoto(await shot.readAsBytes());
    } catch (_) {
      if (mounted) setState(() => _error = 'Không chụp được ảnh.');
    }
  }

  Future<void> _gallery() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    await _usePhoto(await picked.readAsBytes());
  }

  Future<void> _usePhoto(Uint8List raw) async {
    try {
      final prepared = await _asUploadable(raw);
      if (!mounted) return;
      setState(() {
        _captured = prepared.$1;
        _mime = prepared.$2;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Không đọc được ảnh vừa chọn.');
    }
  }

  Future<void> _send() async {
    final bytes = _captured;
    if (_busy || bytes == null) return;
    setState(() => _busy = true);
    try {
      final photo = await widget.photos.upload(
        widget.token,
        bytes,
        _mime,
        newPhotoRequestId(),
        note: _note.text,
      );
      _widgetSynced = true;
      await IosWidgetBridge.showPhoto(bytes, note: photo.note);
      PhotoFeedBus.notifyNewPhoto();
      _note.clear();
      if (mounted) {
        setState(() {
          _captured = null;
          _error = null;
        });
      }
    } on PhotoException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Gửi ảnh thất bại. Bạn có thể thử lại.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<(Uint8List, String)> _asUploadable(Uint8List bytes) async {
    final kind = _imageKind(bytes);
    if (kind != null && bytes.length <= 10 * 1024 * 1024) {
      return (bytes, kind);
    }
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 1600);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final width = image.width;
    final height = image.height;
    image.dispose();
    if (raw == null) throw StateError('empty image');
    final pixels = raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes);
    final decoded = im.Image.fromBytes(
      width: width,
      height: height,
      bytes: pixels.buffer,
      numChannels: 4,
      order: im.ChannelOrder.rgba,
    );
    final jpeg = Uint8List.fromList(im.encodeJpg(decoded, quality: 85));
    if (jpeg.length > 10 * 1024 * 1024) {
      throw StateError('too large');
    }
    return (jpeg, 'image/jpeg');
  }

  void _drag(double upAmount, double height) {
    var next = _shift - upAmount;
    if (_index >= _history.length && next < 0) next = 0;
    if (_index == 0 && next > 0) next = 0;
    next = next.clamp(-height, height);
    setState(() => _shift = next);
  }

  void _endDrag() {
    final height = MediaQuery.sizeOf(context).height;
    var next = _index;
    if (_shift < -height * 0.16 && _index < _history.length) {
      next += 1;
    } else if (_shift > height * 0.16 && _index > 0) {
      next -= 1;
    }
    if (next != _index) {
      _comment.clear();
      _commentError = null;
      _commentOpen = false;
      _commentFocus.unfocus();
    }
    setState(() {
      _index = next;
      _shift = 0;
    });
    _prefetch(next);
  }

  Future<void> _sendComment(PhotoItem photo) async {
    final chat = widget.chat;
    final text = _comment.text.trim();
    if (chat == null || _commentBusy || text.isEmpty) return;
    if (photo.senderId == widget.userId) return;
    setState(() {
      _commentBusy = true;
      _commentError = null;
    });
    try {
      final note = photo.note?.trim();
      final body = note == null || note.isEmpty
          ? '📷 $text'
          : '📷 “${note.length > 60 ? '${note.substring(0, 60)}…' : note}”\n$text';
      await chat.send(body.length > 1000 ? body.substring(0, 1000) : body);
      _comment.clear();
      _commentOpen = false;
      _commentFocus.unfocus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã gửi bình luận vào phòng chat.')),
        );
      }
      await _loadChat();
    } on ApiException catch (error) {
      if (mounted) setState(() => _commentError = error.userMessage);
    } catch (_) {
      if (mounted) setState(() => _commentError = 'Không gửi được bình luận.');
    } finally {
      if (mounted) setState(() => _commentBusy = false);
    }
  }

  Widget _page(int index, Widget cameraView) {
    if (index <= 0) return IgnorePointer(child: cameraView);
    final photo = _photoAt(index);
    if (photo == null) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: Text('Hết ảnh rồi', style: TextStyle(color: Colors.white)),
        ),
      );
    }
    return _historyPage(photo);
  }

  String _senderLabel(PhotoItem photo) {
    if (photo.senderId == widget.userId) return 'Bạn';
    final name = photo.senderDisplayName.trim();
    if (name.isNotEmpty) return name;
    return widget.partnerName;
  }

  Future<void> _react(PhotoItem photo, PhotoReactionType? type) async {
    final index = _history.indexWhere((item) => item.id == photo.id);
    if (index < 0 || _reactBusy) return;
    final previous = _history[index];
    if (previous.reactionBy(widget.userId) == type) return;
    setState(() {
      _reactBusy = true;
      _history[index] = previous.withReaction(userId: widget.userId, type: type);
    });
    try {
      if (type == null) {
        await widget.timeline.clearReaction(photo.id);
      } else {
        await widget.timeline.setReaction(photo.id, type);
      }
    } catch (_) {
      if (!mounted) return;
      final at = _history.indexWhere((item) => item.id == photo.id);
      if (at >= 0) setState(() => _history[at] = previous);
    } finally {
      if (mounted) setState(() => _reactBusy = false);
    }
  }

  Widget _historyPage(PhotoItem photo) {
    final bytes = _bytes[photo.id];
    final place = _history.indexOf(photo) + 1;
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (bytes == null)
            const Center(child: CircularProgressIndicator(color: Colors.white))
          else
            Image.memory(bytes, fit: BoxFit.cover),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xF0000000),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text(
                      '$place/${_history.length} · ${_senderLabel(photo)}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (photo.note != null && photo.note!.isNotEmpty)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, 0, 24, _commentOpen ? 132 : 88),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xF2000000),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Text(
                        photo.note!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_commentOpen &&
                        photo.senderId != widget.userId &&
                        widget.chat != null) ...[
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xE6000000),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: Key('photoComment_${photo.id}'),
                                  controller: _comment,
                                  focusNode: _commentFocus,
                                  enabled: !_commentBusy,
                                  maxLength: 200,
                                  maxLines: 2,
                                  minLines: 1,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                  cursorColor: Colors.white,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    counterText: '',
                                    hintText: 'Bình luận ảnh này…',
                                    hintStyle: TextStyle(color: Color(0xB3FFFFFF), fontSize: 14),
                                    filled: true,
                                    fillColor: Color(0x22FFFFFF),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.all(Radius.circular(10)),
                                      borderSide: BorderSide.none,
                                    ),
                                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  ),
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: (_) => _sendComment(photo),
                                ),
                              ),
                              IconButton(
                                key: Key('sendPhotoComment_${photo.id}'),
                                visualDensity: VisualDensity.compact,
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: _commentBusy ? null : () => _sendComment(photo),
                                icon: _commentBusy
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Icon(Icons.send, size: 20),
                              ),
                              IconButton(
                                key: Key('closePhotoComment_${photo.id}'),
                                tooltip: 'Đóng',
                                visualDensity: VisualDensity.compact,
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  foregroundColor: Colors.white70,
                                ),
                                onPressed: _commentBusy
                                    ? null
                                    : () {
                                        setState(() {
                                          _commentOpen = false;
                                          _commentError = null;
                                        });
                                        _commentFocus.unfocus();
                                      },
                                icon: const Icon(Icons.close, size: 20),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_commentError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _commentError!,
                            style: const TextStyle(color: Color(0xFFFFB4B4), fontSize: 12),
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0x99000000),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
                                child: ReactionBar(
                                  photo: photo,
                                  currentUserId: widget.userId,
                                  busy: _reactBusy,
                                  compact: true,
                                  onSelect: (type) => _react(photo, type),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (photo.senderId != widget.userId &&
                            widget.chat != null &&
                            !_commentOpen)
                          IconButton(
                            key: Key('openPhotoComment_${photo.id}'),
                            tooltip: 'Bình luận ảnh',
                            visualDensity: VisualDensity.compact,
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shadowColor: Colors.transparent,
                              surfaceTintColor: Colors.transparent,
                            ),
                            onPressed: () {
                              setState(() {
                                _commentOpen = true;
                                _commentError = null;
                              });
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) _commentFocus.requestFocus();
                              });
                            },
                            icon: const Icon(Icons.chat_bubble_outline, size: 22),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final dy = event.scrollDelta.dy;
    if (dy == 0) return;
    _drag(dy, MediaQuery.sizeOf(context).height);
    _scrollSnap?.cancel();
    _scrollSnap = Timer(const Duration(milliseconds: 140), _endDrag);
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final camera = _camera;
    final cameraView = _captured != null
        ? Image.memory(_captured!, fit: BoxFit.cover)
        : (camera != null && camera.value.isInitialized
            ? CameraPreview(camera)
            : const ColoredBox(
                color: Colors.black,
                child: Center(child: Icon(Icons.photo_camera_outlined, color: Colors.white70, size: 64)),
              ));
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        // Cảm xúc / bình luận nằm dưới ảnh: không bắt đầu kéo từ vùng đó.
        final bottomGuard = _commentOpen ? 220.0 : 120.0;
        if (_index > 0 && event.position.dy > height - bottomGuard) {
          _finger = false;
          return;
        }
        _finger = true;
        _lastY = event.position.dy;
      },
      onPointerMove: (event) {
        if (!_finger) return;
        final dy = event.position.dy - _lastY;
        _lastY = event.position.dy;
        if (dy == 0) return;
        _drag(-dy, height);
      },
      onPointerUp: (_) {
        _finger = false;
        if (_shift.abs() < 8) {
          if (_shift != 0) setState(() => _shift = 0);
          return;
        }
        _endDrag();
      },
      onPointerCancel: (_) {
        _finger = false;
        _endDrag();
      },
      onPointerSignal: _onSignal,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_shift < 0)
            Transform.translate(
              offset: Offset(0, height + _shift),
              child: _page(_index + 1, cameraView),
            ),
          if (_shift > 0)
            Transform.translate(
              offset: Offset(0, -height + _shift),
              child: _page(_index - 1, cameraView),
            ),
          Transform.translate(
            offset: Offset(0, _shift),
            child: _page(_index, cameraView),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 4, top: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      key: const Key('openMenu'),
                      onPressed: widget.onOpenMenu,
                      icon: const Icon(Icons.menu, color: Colors.white),
                    ),
                    if (_unreadChat.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _ChatNotice(
                          count: _unreadChat.length,
                          sender: _unreadChat.last.senderDisplayName.isEmpty
                              ? widget.partnerName
                              : _unreadChat.last.senderDisplayName,
                          body: _unreadChat.last.body,
                          onTap: _openChat,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (_index == 0)
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    'Vuốt lên · ${widget.partnerName}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          if (_unseenCount > 0 && _index == 0)
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6, right: 16),
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 2,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        final at = _history.indexWhere(
                          (photo) => photo.senderId != widget.userId && !_seen.contains(photo.id),
                        );
                        final next = at < 0 ? (_history.isEmpty ? 0 : 1) : at + 1;
                        setState(() => _index = next);
                        _prefetch(next);
                      },
                      child: SizedBox(
                        key: const Key('unseenCount'),
                        width: 34,
                        height: 34,
                        child: Center(
                          child: Text(
                            _unseenCount > 99 ? '99' : '$_unseenCount',
                            style: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_index == 0)
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.white)),
                  if (_captured != null)
                    TextField(
                      key: const Key('photoNoteField'),
                      controller: _note,
                      maxLength: 80,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                      cursorColor: Colors.white,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xF2000000),
                        hintText: 'Một câu trên ảnh',
                        hintStyle: const TextStyle(color: Color(0xE6FFFFFF)),
                        counterStyle: const TextStyle(color: Colors.white),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        onPressed: _busy ? null : _gallery,
                        icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
                      ),
                      GestureDetector(
                        key: const Key('sendPhoto'),
                        onTap: _busy ? null : (_captured == null ? _shutter : _send),
                        child: Container(
                          width: 74,
                          height: 74,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                            color: _captured == null ? Colors.white : const Color(0xFFC74E70),
                          ),
                          child: Icon(
                            _captured == null ? Icons.circle : Icons.send,
                            color: _captured == null ? Colors.black : Colors.white,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _captured == null ? null : () => setState(() => _captured = null),
                        icon: const Icon(Icons.refresh, color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatNotice extends StatelessWidget {
  const _ChatNotice({
    required this.count,
    required this.sender,
    required this.body,
    required this.onTap,
  });

  final int count;
  final String sender;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xF2000000),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('chatNotice'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 230),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.chat_bubble, color: Colors.white, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        sender,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (count > 1)
                      Text(
                        '$count',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
