import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/moments/data/moments_repository.dart';
import 'package:mobile/features/moments/presentation/moments_screen.dart';
import 'package:mobile/features/timeline/data/timeline_models.dart';
import 'package:mobile/features/timeline/data/timeline_repository.dart';

PhotoItem photo({
  required String id,
  required DateTime createdAt,
  String note = 'Một khoảnh khắc',
}) => PhotoItem(
  id: id,
  coupleId: 'c',
  senderId: 'u',
  senderDisplayName: 'An',
  mimeType: 'image/png',
  sizeBytes: 12,
  createdAt: createdAt,
  imagePath: '/api/v1/photos/$id/image',
  reactions: const [],
  note: note,
);

class FakeMoments implements MomentsRepository {
  FakeMoments({this.photos = const [], this.notes = const []});

  List<PhotoItem> photos;
  List<SealedNote> notes;

  @override
  Future<List<PhotoItem>> onThisDay() async => photos;

  @override
  Future<List<SealedNote>> sealedMessages() async => notes;

  @override
  Future<SealedNote> createSealed({
    required String body,
    required DateTime openOn,
    String? photoId,
  }) async {
    final note = SealedNote(
      id: 'new',
      authorDisplayName: 'Binh',
      openOn: openOn,
      sealed: true,
      body: null,
      hasPhoto: photoId != null,
    );
    notes = [...notes, note];
    return note;
  }
}

class FakeTimeline implements TimelineRepository {
  FakeTimeline({this.photos = const []});

  final List<PhotoItem> photos;

  @override
  Future<PhotoPage> fetchPage({String? cursor, int limit = 20}) async =>
      PhotoPage(items: photos);

  @override
  Future<PhotoItem> fetchPhoto(String id) async =>
      photos.firstWhere((item) => item.id == id);

  @override
  Future<void> setReaction(String photoId, PhotoReactionType type) async {}

  @override
  Future<void> clearReaction(String photoId) async {}

  @override
  Future<Uint8List> fetchImage(String imagePath) async => Uint8List(0);
}

Widget wrap(Widget child) => MaterialApp(theme: ourSpaceTheme, home: child);

void main() {
  test('calendarDaysUntil đếm đúng ngày còn lại', () {
    final now = DateTime(2026, 12, 14, 9);
    expect(calendarDaysUntil(DateTime(2026, 12, 14), now), 0);
    expect(calendarDaysUntil(DateTime(2026, 12, 16), now), 2);
    expect(calendarDaysUntil(DateTime(2026, 12, 10), now), -4);
  });

  testWidgets('năm xưa hiện empty state khi chưa có ảnh', (tester) async {
    await tester.pumpWidget(
      wrap(
        MomentsScreen(
          moments: FakeMoments(),
          timeline: FakeTimeline(),
          userId: 'u',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('onThisDayEmpty')), findsOneWidget);
  });

  testWidgets('năm xưa nhóm ảnh theo năm', (tester) async {
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final year = DateTime.now().year;
    await tester.pumpWidget(
      wrap(
        MomentsScreen(
          moments: FakeMoments(
            photos: [
              photo(id: 'p25', createdAt: DateTime(year - 1, 12, 14, 10), note: 'Cà phê Đà Lạt'),
              photo(id: 'p24', createdAt: DateTime(year - 2, 12, 14, 18), note: 'Biển Vũng Tàu'),
            ],
          ),
          timeline: FakeTimeline(),
          userId: 'u',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cà phê Đà Lạt'), findsOneWidget);
    expect(find.text('Biển Vũng Tàu'), findsOneWidget);
    expect(find.text('1 năm trước'), findsOneWidget);
    expect(find.text('2 năm trước · ${year - 2}'), findsOneWidget);
  });

  testWidgets('phong thư khóa hiện đếm ngày, thư mở hiện full-screen', (tester) async {
    final locked = SealedNote(
      id: 'lock',
      authorDisplayName: 'An',
      openOn: DateTime.now().add(const Duration(days: 5)),
      sealed: true,
      hasPhoto: true,
    );
    final opened = SealedNote(
      id: 'open',
      authorDisplayName: 'Binh',
      openOn: DateTime.now(),
      sealed: false,
      body: 'Nhớ hôm ấy mình đi cà phê.',
      hasPhoto: false,
    );
    await tester.pumpWidget(
      wrap(
        MomentsScreen(
          moments: FakeMoments(notes: [locked, opened]),
          timeline: FakeTimeline(),
          userId: 'u',
          initialTab: 1,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Có ảnh đính kèm'), findsOneWidget);
    expect(find.textContaining('Còn 5 ngày'), findsOneWidget);

    await tester.tap(find.byKey(const Key('capsule_lock')));
    await tester.pumpAndSettle();
    expect(find.text('Phong thư còn khóa'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('capsule_open')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.byKey(const Key('capsuleReveal')), findsOneWidget);
    expect(find.byKey(const Key('capsuleRevealBody')), findsOneWidget);
    expect(find.text('Nhớ hôm ấy mình đi cà phê.'), findsOneWidget);
  });
}
