import '../../../core/network/api_client.dart';
import '../../timeline/data/timeline_models.dart';

class SealedNote {
  const SealedNote({
    required this.id,
    required this.authorDisplayName,
    required this.openOn,
    required this.sealed,
    this.body,
    this.imagePath,
    this.hasPhoto = false,
  });

  final String id;
  final String authorDisplayName;
  final DateTime openOn;
  final bool sealed;
  final String? body;
  final String? imagePath;
  final bool hasPhoto;

  factory SealedNote.fromJson(Map<String, dynamic> json) => SealedNote(
    id: json['id'] as String,
    authorDisplayName: json['authorDisplayName'] as String? ?? '',
    openOn: DateTime.parse(json['openOn'] as String),
    sealed: json['sealed'] as bool? ?? true,
    body: json['body'] as String?,
    imagePath: json['imagePath'] as String?,
    hasPhoto: json['hasPhoto'] as bool? ?? json['imagePath'] != null,
  );
}

/// Số ngày còn lại đến `openOn` (0 = hôm nay, âm = đã qua).
int calendarDaysUntil(DateTime openOn, [DateTime? now]) {
  final today = now ?? DateTime.now();
  final start = DateTime(today.year, today.month, today.day);
  final open = DateTime(openOn.year, openOn.month, openOn.day);
  return open.difference(start).inDays;
}

abstract class MomentsRepository {
  Future<List<PhotoItem>> onThisDay();
  Future<List<SealedNote>> sealedMessages();
  Future<SealedNote> createSealed({
    required String body,
    required DateTime openOn,
    String? photoId,
  });
}

class ApiMomentsRepository implements MomentsRepository {
  ApiMomentsRepository(this._client);
  final ApiClient _client;

  int get offsetMinutes => DateTime.now().timeZoneOffset.inMinutes;

  @override
  Future<List<PhotoItem>> onThisDay() async {
    final json = await _client.getJson(
      '/api/v1/photos/on-this-day',
      query: {'offsetMinutes': offsetMinutes},
    );
    final list = json['items'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => PhotoItem.fromJson(item.cast<String, dynamic>()))
        .toList();
  }

  @override
  Future<List<SealedNote>> sealedMessages() async {
    final json = await _client.getJson(
      '/api/v1/sealed-messages',
      query: {'offsetMinutes': offsetMinutes},
    );
    return (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => SealedNote.fromJson(item.cast<String, dynamic>()))
        .toList();
  }

  @override
  Future<SealedNote> createSealed({
    required String body,
    required DateTime openOn,
    String? photoId,
  }) async {
    final date =
        '${openOn.year.toString().padLeft(4, '0')}-${openOn.month.toString().padLeft(2, '0')}-${openOn.day.toString().padLeft(2, '0')}';
    return SealedNote.fromJson(
      await _client.postJson(
        '/api/v1/sealed-messages',
        body: {
          'body': body,
          'openOn': date,
          'offsetMinutes': offsetMinutes,
          'photoId': ?photoId,
        },
      ),
    );
  }
}
