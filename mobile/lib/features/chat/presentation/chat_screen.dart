import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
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
              for (final message in _items)
                Align(
                  alignment: message.senderId == widget.userId ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: const BoxConstraints(maxWidth: 280),
                    decoration: BoxDecoration(
                      color: message.isPhotoComment
                          ? (message.senderId == widget.userId
                              ? const Color(0xFF8E3A55)
                              : const Color(0xFFE8D4D8))
                          : (message.senderId == widget.userId
                              ? const Color(0xFFC74E70)
                              : const Color(0xFFF3E6E8)),
                      borderRadius: BorderRadius.circular(18),
                      border: message.isPhotoComment
                          ? Border.all(
                              color: message.senderId == widget.userId
                                  ? const Color(0x66FFFFFF)
                                  : const Color(0x66C74E70),
                            )
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (message.isPhotoComment)
                          Text(
                            'Bình luận ảnh',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: message.senderId == widget.userId
                                  ? const Color(0xE6FFFFFF)
                                  : const Color(0xFF8E3A55),
                            ),
                          ),
                        if (message.isPhotoComment) const SizedBox(height: 4),
                        Text(
                          message.body,
                          style: TextStyle(
                            color: message.senderId == widget.userId
                                ? Colors.white
                                : const Color(0xFF29262B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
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
}
