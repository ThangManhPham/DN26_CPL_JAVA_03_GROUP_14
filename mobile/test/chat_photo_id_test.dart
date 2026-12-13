import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/chat/data/chat_repository.dart';

void main() {
  test('parses photo id from encoded comment', () {
    const id = 'fbc1a781-2249-4ed8-98bd-3ce6d49837b0';
    final body = ChatMessage.encodePhotoComment(photoId: id, text: 'nhu cc');
    final msg = ChatMessage(
      id: '1',
      senderId: 'a',
      senderDisplayName: 'A',
      body: body,
      createdAt: DateTime.utc(2026),
    );
    expect(msg.isPhotoComment, isTrue);
    expect(msg.photoId, id);
    expect(msg.displayBody, 'nhu cc');
  });

  test('legacy photo comment keeps display text', () {
    final msg = ChatMessage(
      id: '2',
      senderId: 'a',
      senderDisplayName: 'A',
      body: '📷 như cc',
      createdAt: DateTime.utc(2026),
    );
    expect(msg.isPhotoComment, isTrue);
    expect(msg.photoId, isNull);
    expect(msg.displayBody, 'như cc');
  });
}
