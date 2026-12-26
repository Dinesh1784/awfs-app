import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../models/user.dart';

final usersRepositoryProvider = Provider(
  (ref) => UsersRepository(ref.watch(dioProvider)),
);

class UsersRepository {
  UsersRepository(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<UserStats> stats() => _call(() async {
    final r = await _dio.get('/users/stats');
    return UserStats.fromJson(r.data);
  });

  /// Uses /search when [query] is non-empty, otherwise the filtered list.
  Future<PageResult<User>> list({
    String query = '',
    Role? role,
    UserStatus? status,
    int page = 0,
    int size = 15,
  }) => _call(() async {
    final params = <String, dynamic>{
      'page': page,
      'size': size,
      'role': ?role?.api,
    };
    final Response r;
    if (query.trim().isNotEmpty) {
      r = await _dio.get(
        '/users/search',
        queryParameters: {...params, 'q': query.trim()},
      );
    } else {
      r = await _dio.get(
        '/users',
        queryParameters: {...params, 'status': ?status?.api},
      );
    }
    return PageResult.fromJson(r.data, User.fromJson);
  });

  Future<User> get(String code) =>
      _call(() async => User.fromJson((await _dio.get('/users/$code')).data));

  Future<User> create(Role role, UserDetails details) => _call(() async {
    final r = await _dio.post(
      '/users',
      data: {'role': role.api, 'details': details.toJson()},
    );
    return User.fromJson(r.data);
  });

  Future<User> update(String code, UserDetails details) => _call(
    () async => User.fromJson(
      (await _dio.put('/users/$code', data: details.toJson())).data,
    ),
  );

  Future<User> setStatus(String code, UserStatus status) => _call(
    () async => User.fromJson(
      (await _dio.patch(
        '/users/$code/status',
        data: {'status': status.api},
      )).data,
    ),
  );

  Future<void> uploadPhoto(String code, Uint8List bytes, String fileName) =>
      _call(() async {
        final ext = fileName.toLowerCase().split('.').last;
        final type = ext == 'png' ? 'png' : 'jpeg';
        await _dio.post(
          '/users/$code/photo',
          data: FormData.fromMap({
            'file': MultipartFile.fromBytes(
              bytes,
              filename: fileName,
              contentType: DioMediaType('image', type),
            ),
          }),
        );
      });

  Future<List<PhotoInfo>> photos(String code) => _call(() async {
    final r = await _dio.get('/users/$code/photos');
    return (r.data as List).map((e) => PhotoInfo.fromJson(e)).toList();
  });

  static String photoByIdUrl(String code, String photoId) =>
      '${AppConfig.apiBaseUrl}/users/$code/photos/$photoId';
}
