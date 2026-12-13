import 'date_plan_repository.dart';

class MemoryVisit {
  const MemoryVisit({
    required this.planId,
    required this.planTitle,
    required this.date,
    required this.task,
    this.done = false,
  });

  final String planId;
  final String planTitle;
  final String date;
  final String task;
  final bool done;
}

class MemoryPlace {
  const MemoryPlace({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    required this.visits,
    this.address,
  });

  final String id;
  final String name;
  final String? address;
  final double lat;
  final double lon;
  final List<MemoryVisit> visits;
}

/// Gom to-do có toạ độ thành ghim. Cùng chỗ (~11m) thì gộp một pin.
List<MemoryPlace> memoryPlacesFrom(List<DatePlanItem> plans) {
  final groups = <String, MemoryPlace>{};
  for (final plan in plans) {
    for (final step in plan.steps) {
      final lat = step.lat;
      final lon = step.lon;
      final name = step.placeName?.trim();
      if (lat == null || lon == null || name == null || name.isEmpty) continue;
      final id = '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)}';
      final visit = MemoryVisit(
        planId: plan.id,
        planTitle: plan.title,
        date: step.date,
        task: step.task,
        done: step.done,
      );
      final existing = groups[id];
      if (existing == null) {
        groups[id] = MemoryPlace(
          id: id,
          name: name,
          address: step.address,
          lat: lat,
          lon: lon,
          visits: [visit],
        );
      } else {
        groups[id] = MemoryPlace(
          id: existing.id,
          name: existing.name,
          address: existing.address ?? step.address,
          lat: existing.lat,
          lon: existing.lon,
          visits: [...existing.visits, visit],
        );
      }
    }
  }
  final places = groups.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return places;
}
