import '../../../core/network/api_client.dart';

class AlbumSummary {
  const AlbumSummary({required this.id, required this.title, required this.photoCount});

  final String id;
  final String title;
  final int photoCount;

  factory AlbumSummary.fromJson(Map<String, dynamic> json) => AlbumSummary(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    photoCount: (json['photoCount'] as num?)?.toInt() ?? 0,
  );
}

class AlbumPhotoItem {
  const AlbumPhotoItem({required this.photoId, required this.imagePath});

  final String photoId;
  final String imagePath;

  factory AlbumPhotoItem.fromJson(Map<String, dynamic> json) => AlbumPhotoItem(
    photoId: json['photoId'] as String,
    imagePath: json['imagePath'] as String? ?? '',
  );
}

class AlbumDetail {
  const AlbumDetail({
    required this.id,
    required this.title,
    required this.photos,
  });

  final String id;
  final String title;
  final List<AlbumPhotoItem> photos;

  factory AlbumDetail.fromJson(Map<String, dynamic> json) => AlbumDetail(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    photos: (json['photos'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => AlbumPhotoItem.fromJson(item.cast<String, dynamic>()))
        .toList(growable: false),
  );
}

class MemoryStoryDraft {
  const MemoryStoryDraft({required this.id, required this.storyText, required this.status});

  final String id;
  final String storyText;
  final String status;

  factory MemoryStoryDraft.fromJson(Map<String, dynamic> json) => MemoryStoryDraft(
    id: json['id'] as String,
    storyText: json['storyText'] as String? ?? '',
    status: json['status'] as String? ?? 'DRAFT',
  );
}

class ApiAlbumRepository {
  ApiAlbumRepository(this._client);

  final ApiClient _client;

  Future<List<AlbumSummary>> list() async {
    final json = await _client.getJson('/api/v1/albums');
    return (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => AlbumSummary.fromJson(item.cast<String, dynamic>()))
        .toList(growable: false);
  }

  Future<AlbumDetail> create(String title) async =>
      AlbumDetail.fromJson(await _client.postJson('/api/v1/albums', body: {'title': title}));

  Future<AlbumDetail> detail(String id) async =>
      AlbumDetail.fromJson(await _client.getJson('/api/v1/albums/$id'));

  Future<AlbumDetail> addPhoto(String albumId, String photoId) async =>
      AlbumDetail.fromJson(await _client.putJson('/api/v1/albums/$albumId/photos/$photoId'));

  Future<AlbumDetail> removePhoto(String albumId, String photoId) async =>
      AlbumDetail.fromJson(await _client.deleteJson('/api/v1/albums/$albumId/photos/$photoId'));

  Future<MemoryStoryDraft> draftStory({
    required String albumId,
    required List<String> photoIds,
    String? notes,
  }) async => MemoryStoryDraft.fromJson(
    await _client.postJson(
      '/api/v1/ai/memory-stories',
      body: {
        'albumId': albumId,
        'selectedPhotoIds': photoIds,
        'notes': ?notes,
        'consent': true,
      },
    ),
  );

  Future<MemoryStoryDraft> editStory(String id, String storyText) async =>
      MemoryStoryDraft.fromJson(
        await _client.patchJson('/api/v1/ai/memory-stories/$id', body: {'storyText': storyText}),
      );
}
