import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/planner/data/date_plan_repository.dart';
import 'package:mobile/features/planner/data/memory_places.dart';

DatePlanItem plan({
  required String id,
  required String title,
  required List<PlanStep> steps,
}) => DatePlanItem(
  id: id,
  title: title,
  city: 'Huế',
  budgetAmount: 0,
  currency: 'VND',
  durationMinutes: 120,
  interests: '',
  status: 'MANUAL',
  verified: false,
  steps: steps,
);

PlanStep step({
  required String id,
  String placeName = 'Starbucks',
  String? address,
  double? lat = 16.46,
  double? lon = 107.59,
  String task = 'Cà phê',
}) => PlanStep(
  id: id,
  date: '2026-12-14',
  time: '18:00',
  task: task,
  placeName: placeName,
  address: address,
  lat: lat,
  lon: lon,
);

void main() {
  test('gom to-do có toạ độ, bỏ chỗ chưa ghim', () {
    final places = memoryPlacesFrom([
      plan(
        id: 'p1',
        title: 'Huế',
        steps: [
          step(id: 'a', address: 'Lê Lợi'),
          step(id: 'b', placeName: 'Chưa ghim', lat: null, lon: null),
          step(id: 'c', placeName: 'Starbucks', lat: 16.4601, lon: 107.5901, task: 'Lần 2'),
        ],
      ),
    ]);
    expect(places, hasLength(1));
    expect(places.single.name, 'Starbucks');
    expect(places.single.visits, hasLength(2));
    expect(places.single.address, 'Lê Lợi');
  });

  test('không tạo pin khi thiếu tên quán', () {
    expect(
      memoryPlacesFrom([
        plan(
          id: 'p2',
          title: 'Huế',
          steps: [step(id: 'x', placeName: '', lat: 16.4, lon: 107.5)],
        ),
      ]),
      isEmpty,
    );
  });
}
