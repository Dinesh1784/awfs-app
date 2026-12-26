import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../models/program.dart';

final programsRepositoryProvider = Provider(
  (ref) => ProgramsRepository(ref.watch(dioProvider)),
);

class ProgramsRepository {
  ProgramsRepository(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<List<Program>> list() => _call(() async {
    final r = await _dio.get('/programs');
    return (r.data as List).map((e) => Program.fromJson(e)).toList();
  });

  Future<void> create(String name, String? description, bool requiresTrainer) =>
      _call(
        () => _dio.post(
          '/programs',
          data: {
            'name': name,
            'description': description,
            'requiresTrainer': requiresTrainer,
          },
        ),
      );

  Future<void> update(
    String id,
    String name,
    String? description,
    bool requiresTrainer,
  ) => _call(
    () => _dio.put(
      '/programs/$id',
      data: {
        'name': name,
        'description': description,
        'requiresTrainer': requiresTrainer,
      },
    ),
  );

  Future<void> setActive(String id, bool active) =>
      _call(() => _dio.patch('/programs/$id/status', data: {'active': active}));

  Future<void> makeDefault(String id) =>
      _call(() => _dio.patch('/programs/$id/default'));

  Future<void> addPlan(String programId, DurationType d, double price) => _call(
    () => _dio.post(
      '/programs/$programId/plans',
      data: {'durationType': d.api, 'price': price},
    ),
  );

  Future<void> updatePrice(String planId, double price, String? description) =>
      _call(
        () => _dio.put(
          '/plans/$planId',
          data: {'price': price, 'description': description},
        ),
      );

  Future<void> setPlanActive(String planId, bool active) => _call(
    () => _dio.patch('/plans/$planId/status', data: {'active': active}),
  );
}
