import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

enum DurationType {
  monthly('MONTHLY', 'Monthly', 1),
  quarterly('QUARTERLY', 'Quarterly', 3),
  halfYearly('HALF_YEARLY', 'Half-yearly', 6),
  annual('ANNUAL', 'Annual', 12);

  const DurationType(this.api, this.label, this.months);
  final String api;
  final String label;
  final int months;
  static DurationType fromApi(String v) => values.firstWhere((e) => e.api == v);
}

/// Pastel pair for each program colour key stored by the backend.
Pastel programPastel(String key) => switch (key) {
  'VIOLET' => Pastel.violet,
  'TEAL' => Pastel.teal,
  'AMBER' => Pastel.amber,
  'ROSE' => Pastel.rose,
  'GREEN' => Pastel.green,
  'BLUE' => const Pastel(Color(0xFFDBEAFE), Color(0xFF1D4ED8)),
  'ORANGE' => const Pastel(Color(0xFFFFEDD5), Color(0xFFC2410C)),
  'INDIGO' => const Pastel(Color(0xFFE0E7FF), Color(0xFF4338CA)),
  _ => Pastel.grey,
};

class Plan {
  Plan(this.id, this.durationType, this.price, this.description, this.active);
  final String id;
  final DurationType durationType;
  final double price;
  final String? description;
  final bool active;

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
    j['id'],
    DurationType.fromApi(j['durationType']),
    (j['price'] as num).toDouble(),
    j['description'],
    j['active'],
  );
}

class Program {
  Program({
    required this.id,
    required this.name,
    this.description,
    required this.color,
    required this.isDefault,
    required this.requiresTrainer,
    required this.active,
    required this.plans,
  });

  final String id;
  final String name;
  final String? description;
  final String color;
  final bool isDefault;
  final bool requiresTrainer;
  final bool active;
  final List<Plan> plans;

  Pastel get pastel => programPastel(color);

  /// The active plan for a duration, if any.
  Plan? activePlan(DurationType d) =>
      plans.where((p) => p.active && p.durationType == d).firstOrNull;

  factory Program.fromJson(Map<String, dynamic> j) => Program(
    id: j['id'],
    name: j['name'],
    description: j['description'],
    color: j['color'],
    isDefault: j['isDefault'],
    requiresTrainer: j['requiresTrainer'],
    active: j['active'],
    plans: (j['plans'] as List).map((e) => Plan.fromJson(e)).toList(),
  );
}
