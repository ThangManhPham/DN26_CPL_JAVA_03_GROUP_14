import 'dart:typed_data';

import '../../../core/network/api_client.dart';

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderDisplayName,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String senderId;
  final String senderDisplayName;
  final String body;
  final DateTime createdAt;

  static final RegExp _photoIdLine = RegExp(
    r'📷#([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})',
  );

  /// Tin từ ô bình luận dưới ảnh đối phương (đầu tin có 📷).
  bool get isPhotoComment => body.contains('📷');

  /// Id ảnh gắn trong tin dạng `📷#<uuid>...`. Tin cũ không có id → null.
  String? get photoId {
    final match = _photoIdLine.firstMatch(body);
    return match?.group(1);
  }

  /// Nội dung hiển thị: bỏ prefix máy đọc, giữ note/câu bình luận.
  String get displayBody {
    if (!isPhotoComment) return body;
    var rest = body;
    final withId = _photoIdLine.firstMatch(rest);
    if (withId != null) {
      rest = rest.substring(withId.end);
    } else if (rest.startsWith('📷')) {
      rest = rest.replaceFirst(RegExp(r'^📷\s*'), '');
    }
    return rest.trim();
  }

  /// Ghép body gửi lên API khi bình luận một ảnh timeline.
  static String encodePhotoComment({
    required String photoId,
    required String text,
    String? note,
  }) {
    final trimmed = text.trim();
    final noteText = note?.trim();
    if (noteText == null || noteText.isEmpty) {
      return '📷#$photoId\n$trimmed';
    }
    final clipped = noteText.length > 60 ? '${noteText.substring(0, 60)}…' : noteText;
    return '📷#$photoId\n“$clipped”\n$trimmed';
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String,
    senderId: json['senderId'] as String,
    senderDisplayName: json['senderDisplayName'] as String? ?? '',
    body: json['body'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}

class ApiChatRepository {
  ApiChatRepository(this._client);
  final ApiClient _client;

  Future<List<ChatMessage>> list() async {
    final json = await _client.getJson('/api/v1/messages');
    return (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => ChatMessage.fromJson(item.cast<String, dynamic>()))
        .toList(growable: false);
  }

  Future<ChatMessage> send(String body) async => ChatMessage.fromJson(
    await _client.postJson('/api/v1/messages', body: {'body': body}),
  );

  /// Thumbnail ảnh gắn bình luận — cùng endpoint private của timeline.
  Future<Uint8List> fetchPhotoBytes(String photoId) =>
      _client.getBytes('/api/v1/photos/$photoId/image');
}
