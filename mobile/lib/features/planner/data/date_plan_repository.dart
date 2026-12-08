import '../../../core/network/api_client.dart';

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
  );

  Map<String, dynamic> toBody({bool consent = false}) => {
    'title': title,
    'city': city,
    'budgetAmount': budgetAmount,
    'currency': currency,
    'durationMinutes': durationMinutes,
    'interests': interests,
    'notes': ?notes,
    if (consent) 'consent': true,
  };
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

  Future<DatePlanItem> edit(DatePlanItem plan) async => DatePlanItem.fromJson(
    await _client.patchJson('/api/v1/date-plans/${plan.id}', body: plan.toBody()),
  );

  Future<DatePlanItem> suggest({
    required String city,
    required int budgetAmount,
    required int durationMinutes,
    required String interests,
  }) async => DatePlanItem.fromJson(
    await _client.postJson(
      '/api/v1/ai/date-plans',
      body: {
        'city': city,
        'budgetAmount': budgetAmount,
        'currency': 'VND',
        'durationMinutes': durationMinutes,
        'interests': interests,
        'consent': true,
      },
    ),
  );
}
