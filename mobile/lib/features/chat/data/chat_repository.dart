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

  /// Tin từ ô bình luận dưới ảnh đối phương (đầu tin có 📷).
  bool get isPhotoComment => body.startsWith('📷');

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
}
