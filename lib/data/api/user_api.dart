import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_envelope.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/network_providers.dart';
import '../../domain/entities/user.dart';

/// `/api/v1/users/me`.
class UserApi {
  UserApi(this._dio);

  final Dio _dio;

  Future<User> me() async {
    try {
      final res = await _dio.get<Object?>('/users/me');
      return User.fromJson(ApiEnvelope.unwrapObject(res.data, statusCode: res.statusCode));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<User> updateProfile(ProfileUpdate update) async {
    try {
      final res = await _dio.put<Object?>('/users/me', data: update.toJson());
      return User.fromJson(ApiEnvelope.unwrapObject(res.data, statusCode: res.statusCode));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final userApiProvider = Provider<UserApi>((ref) => UserApi(ref.watch(dioProvider)));
