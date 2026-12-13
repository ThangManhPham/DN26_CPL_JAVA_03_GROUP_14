import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/widgets/vietnamese_text_field.dart';
import '../data/chat_repository.dart';
import '../data/chat_seen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chat, required this.userId, required this.partnerName});

  final ApiChatRepository chat;
  final String userId;
  final String partnerName;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final Map<String, Future<Uint8List>> _thumbFutures = {};
  List<ChatMessage> _items = const [];
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final items = await widget.chat.list();
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
      });
      await markChatSeen(widget.userId, items.map((message) => message.id));
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    } on ApiException catch (error) {
      if (mounted && !silent) setState(() => _error = error.userMessage);
    }
  }

  Future<Uint8List> _thumbFor(String photoId) => _thumbFutures.putIfAbsent(
        photoId,
        () => widget.chat.fetchPhotoBytes(photoId),
      );

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty) return;
    try {
      await widget.chat.send(body);
      _text.clear();
      await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.partnerName)),
    body: Column(
      children: [
        if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            children: [
              for (final message in _items) _bubble(message),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: VietnameseTextField(
                    key: const Key('chatField'),
                    controller: _text,
                    decoration: const InputDecoration(hintText: 'Nhắn cho người ấy'),
                  ),
                ),
                IconButton(onPressed: _send, icon: const Icon(Icons.send)),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _bubble(ChatMessage message) {
    final mine = message.senderId == widget.userId;
    final photoId = message.photoId;
    final labelColor = mine ? const Color(0xE6FFFFFF) : const Color(0xFF8E3A55);
    final textColor = mine ? Colors.white : const Color(0xFF29262B);
    final chipColor = mine ? const Color(0x33FFFFFF) : const Color(0x22C74E70);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: EdgeInsets.all(message.isPhotoComment ? 8 : 12),
        constraints: const BoxConstraints(maxWidth: 280),
        decoration: BoxDecoration(
          color: message.isPhotoComment
              ? (mine ? const Color(0xFF8E3A55) : const Color(0xFFE8D4D8))
              : (mine ? const Color(0xFFC74E70) : const Color(0xFFF3E6E8)),
          borderRadius: BorderRadius.circular(18),
          border: message.isPhotoComment
              ? Border.all(color: mine ? const Color(0x66FFFFFF) : const Color(0x66C74E70))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.isPhotoComment) ...[
              if (photoId != null)
                _PhotoThumb(
                  future: _thumbFor(photoId),
                  mine: mine,
                )
              else
                _PhotoFallback(mine: mine),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: chipColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.photo_camera, size: 14, color: labelColor),
                        const SizedBox(width: 4),
                        Text(
                          'Bình luận ảnh',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: labelColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            Text(
              message.isPhotoComment ? message.displayBody : message.body,
              style: TextStyle(color: textColor, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.future, required this.mine});

  final Future<Uint8List> future;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: FutureBuilder<Uint8List>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.hasData && snapshot.data!.isNotEmpty) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(
                    snapshot.data!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => _PhotoFallback(mine: mine),
                  ),
                  const Positioned(
                    left: 8,
                    bottom: 8,
                    child: Icon(Icons.photo_camera, color: Colors.white, size: 18, shadows: [
                      Shadow(color: Color(0xCC000000), blurRadius: 6),
                    ]),
                  ),
                ],
              );
            }
            if (snapshot.hasError) return _PhotoFallback(mine: mine);
            return ColoredBox(
              color: mine ? const Color(0x33FFFFFF) : const Color(0x22000000),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: mine ? Colors.white70 : const Color(0xFF8E3A55),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback({required this.mine});

  final bool mine;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: mine ? const Color(0x33FFFFFF) : const Color(0x22000000),
        child: SizedBox(
          width: double.infinity,
          height: 120,
          child: Center(
            child: Icon(
              Icons.photo_camera,
              size: 36,
              color: mine ? Colors.white : const Color(0xFF8E3A55),
            ),
          ),
        ),
      ),
    );
  }
}
