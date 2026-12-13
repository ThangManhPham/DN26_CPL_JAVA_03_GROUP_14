import '../../../core/network/api_client.dart';

class PlanStep {
  const PlanStep({
    required this.id,
    required this.date,
    required this.time,
    required this.task,
    this.placeName,
    this.address,
    this.lat,
    this.lon,
    this.done = false,
  });

  final String id;
  /// Ngày hẹn dạng `YYYY-MM-DD` (cùng một kế hoạch có thể nhiều ngày).
  final String date;
  final String time;
  final String task;
  final String? placeName;
  final String? address;
  final double? lat;
  final double? lon;
  final bool done;

  PlanStep copyWith({
    String? id,
    String? date,
    String? time,
    String? task,
    String? placeName,
    String? address,
    double? lat,
    double? lon,
    bool? done,
    bool clearPlace = false,
  }) => PlanStep(
    id: id ?? this.id,
    date: date ?? this.date,
    time: time ?? this.time,
    task: task ?? this.task,
    placeName: clearPlace ? null : (placeName ?? this.placeName),
    address: clearPlace ? null : (address ?? this.address),
    lat: clearPlace ? null : (lat ?? this.lat),
    lon: clearPlace ? null : (lon ?? this.lon),
    done: done ?? this.done,
  );

  factory PlanStep.fromJson(Map<String, dynamic> json) => PlanStep(
    id: json['id'] as String? ?? '',
    date: json['date'] as String? ?? _todayIso(),
    time: json['time'] as String? ?? '18:00',
    task: json['task'] as String? ?? '',
    placeName: json['placeName'] as String?,
    address: json['address'] as String?,
    lat: (json['lat'] as num?)?.toDouble(),
    lon: (json['lon'] as num?)?.toDouble(),
    done: json['done'] as bool? ?? false,
  );

  Map<String, dynamic> toBody() => {
    'id': id,
    'date': date,
    'time': time,
    'task': task,
    'placeName': ?placeName,
    'address': ?address,
    'lat': ?lat,
    'lon': ?lon,
    'done': done,
  };
}

class DatePlanItem {
  const DatePlanItem({
    required this.id,
    required this.title,
    required this.city,
    required this.budgetAmount,
    required this.currency,
    required this.durationMinutes,
    required this.interests,
    required this.status,
    required this.verified,
    this.notes,
    this.suggestion,
    this.disclaimer,
    this.version = 0,
    this.steps = const [],
    this.calendarEventId,
  });

  final String id;
  final String title;
  final String city;
  final int budgetAmount;
  final String currency;
  final int durationMinutes;
  final String interests;
  final String? notes;
  final String? suggestion;
  final String status;
  final bool verified;
  final String? disclaimer;
  final int version;
  final List<PlanStep> steps;
  final String? calendarEventId;

  DatePlanItem copyWith({
    String? title,
    String? city,
    String? interests,
    int? version,
    List<PlanStep>? steps,
    String? calendarEventId,
  }) => DatePlanItem(
    id: id,
    title: title ?? this.title,
    city: city ?? this.city,
    budgetAmount: budgetAmount,
    currency: currency,
    durationMinutes: durationMinutes,
    interests: interests ?? this.interests,
    status: status,
    verified: verified,
    notes: notes,
    suggestion: suggestion,
    disclaimer: disclaimer,
    version: version ?? this.version,
    steps: steps ?? this.steps,
    calendarEventId: calendarEventId ?? this.calendarEventId,
  );

  factory DatePlanItem.fromJson(Map<String, dynamic> json) => DatePlanItem(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    city: json['city'] as String? ?? '',
    budgetAmount: (json['budgetAmount'] as num?)?.toInt() ?? 0,
    currency: json['currency'] as String? ?? 'VND',
    durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
    interests: json['interests'] as String? ?? '',
    notes: json['notes'] as String?,
    suggestion: json['suggestion'] as String?,
    status: json['status'] as String? ?? 'MANUAL',
    verified: json['verified'] as bool? ?? false,
    disclaimer: json['disclaimer'] as String?,
    version: (json['version'] as num?)?.toInt() ?? 0,
    calendarEventId: json['calendarEventId'] as String?,
    steps: (json['steps'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => PlanStep.fromJson(item.cast<String, dynamic>()))
        .toList(growable: false),
  );

  Map<String, dynamic> toBody({bool consent = false}) => {
    'title': title,
    'city': city,
    'budgetAmount': budgetAmount,
    'currency': currency,
    'durationMinutes': durationMinutes,
    'interests': interests,
    'notes': ?notes,
    'steps': steps.map((step) => step.toBody()).toList(growable: false),
    'version': version,
    if (consent) 'consent': true,
  };
}

class MapPlace {
  const MapPlace({
    required this.id,
    required this.name,
    required this.kind,
    required this.lat,
    required this.lon,
    this.cuisine,
    this.address,
    this.openingHours,
    this.reviewNote,
    this.metersAway,
  });

  final String id;
  final String name;
  final String kind;
  final double lat;
  final double lon;
  final String? cuisine;
  final String? address;
  final String? openingHours;
  final String? reviewNote;
  final int? metersAway;

  factory MapPlace.fromJson(Map<String, dynamic> json) => MapPlace(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    kind: json['kind'] as String? ?? 'Quán',
    lat: (json['lat'] as num?)?.toDouble() ?? 0,
    lon: (json['lon'] as num?)?.toDouble() ?? 0,
    cuisine: json['cuisine'] as String?,
    address: json['address'] as String?,
    openingHours: json['openingHours'] as String?,
    reviewNote: json['reviewNote'] as String?,
    metersAway: (json['metersAway'] as num?)?.round(),
  );

  Map<String, dynamic> toBody() => {
    'name': name,
    'address': address,
    'lat': lat,
    'lon': lon,
  };
}

class PlaceSearchResult {
  const PlaceSearchResult({
    required this.centerLat,
    required this.centerLon,
    required this.items,
    this.intent,
    this.intentLabel,
  });

  final double centerLat;
  final double centerLon;
  final List<MapPlace> items;
  final String? intent;
  final String? intentLabel;

  factory PlaceSearchResult.fromJson(Map<String, dynamic> json) => PlaceSearchResult(
    centerLat: (json['centerLat'] as num?)?.toDouble() ?? 0,
    centerLon: (json['centerLon'] as num?)?.toDouble() ?? 0,
    intent: json['intent'] as String?,
    intentLabel: json['intentLabel'] as String?,
    items: (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => MapPlace.fromJson(item.cast<String, dynamic>()))
        .toList(growable: false),
  );
}

class ApiDatePlanRepository {
  ApiDatePlanRepository(this._client);

  final ApiClient _client;

  Future<List<DatePlanItem>> list() async {
    final json = await _client.getJson('/api/v1/date-plans');
    return (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => DatePlanItem.fromJson(item.cast<String, dynamic>()))
        .toList(growable: false);
  }

  Future<DatePlanItem> create(DatePlanItem plan) async =>
      DatePlanItem.fromJson(await _client.postJson('/api/v1/date-plans', body: plan.toBody()));

  Future<DatePlanItem> get(String id) async =>
      DatePlanItem.fromJson(await _client.getJson('/api/v1/date-plans/$id'));

  Future<DatePlanItem> edit(DatePlanItem plan) async => DatePlanItem.fromJson(
    await _client.patchJson('/api/v1/date-plans/${plan.id}', body: plan.toBody()),
  );

  Future<void> delete(String id) async {
    await _client.deleteJson('/api/v1/date-plans/$id');
  }

  Future<DatePlanItem> toCalendar(String id) async {
    await _client.postJson('/api/v1/date-plans/$id/calendar');
    return get(id);
  }

  Future<DatePlanItem> suggest({
    required String city,
    required int durationMinutes,
    required String interests,
    String? notes,
    List<MapPlace> places = const [],
    List<PlanStep> steps = const [],
  }) async => DatePlanItem.fromJson(
    await _client.postJson(
      '/api/v1/ai/date-plans',
      receiveTimeout: const Duration(seconds: 60),
      body: {
        'city': city,
        'budgetAmount': 0,
        'currency': 'VND',
        'durationMinutes': durationMinutes,
        'interests': interests,
        'notes': ?notes,
        'consent': true,
        'persist': false,
        'places': places.map((place) => place.toBody()).toList(growable: false),
        'steps': steps.map((step) => step.toBody()).toList(growable: false),
      },
    ),
  );

  Future<PlaceSearchResult> searchPlaces(String city, {String? need, String? query}) async => PlaceSearchResult.fromJson(
    await _client.getJson('/api/v1/places', query: {
      'city': city,
      if (need != null && need.trim().isNotEmpty) 'need': need.trim(),
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    }),
  );
}

String _todayIso() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}
