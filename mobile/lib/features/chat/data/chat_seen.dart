import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const FlutterSecureStorage _store = FlutterSecureStorage(
  iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
);

String _key(String userId) => 'ourspace.seenChat.$userId';

Future<Set<String>> readSeenChat(String userId) async {
  try {
    final raw = await _store.read(key: _key(userId));
    return (raw ?? '').split(',').where((id) => id.isNotEmpty).toSet();
  } catch (_) {
    return {};
  }
}

Future<void> markChatSeen(String userId, Iterable<String> ids) async {
  final next = ids.where((id) => id.isNotEmpty).toList(growable: false);
  if (next.isEmpty) return;
  final seen = await readSeenChat(userId);
  seen.addAll(next);
  final kept = seen.toList();
  if (kept.length > 200) kept.removeRange(0, kept.length - 200);
  try {
    await _store.write(key: _key(userId), value: kept.join(','));
  } catch (_) {}
}
