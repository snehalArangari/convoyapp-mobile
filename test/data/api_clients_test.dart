import 'package:convoyapp/core/network/api_exception.dart';
import 'package:convoyapp/data/api/auth_api.dart';
import 'package:convoyapp/data/api/user_api.dart';
import 'package:convoyapp/domain/entities/user.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/fake_http.dart';

class MockDio extends Mock implements Dio {}

Response<Object?> ok(Object? data, String path) => Response<Object?>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'success': true, 'data': data, 'error': null},
    );

DioException httpError(int status, String code, String path, {Object? details}) => DioException(
      requestOptions: RequestOptions(path: path),
      type: DioExceptionType.badResponse,
      response: Response<Object?>(
        requestOptions: RequestOptions(path: path),
        statusCode: status,
        data: {
          'success': false,
          'data': null,
          'error': {'code': code, 'message': code, 'details': details},
        },
      ),
    );

void main() {
  late MockDio dio;

  setUp(() => dio = MockDio());

  group('AuthApi', () {
    test('requestOtp posts the phone and returns the validity', () async {
      when(() => dio.post<Object?>('/auth/otp/request', data: any(named: 'data'), options: any(named: 'options')))
          .thenAnswer((_) async => ok({'expiresInSeconds': 300}, '/auth/otp/request'));

      final validity = await AuthApi(dio).requestOtp('+919876543210');

      expect(validity, const Duration(minutes: 5));
      final captured = verify(() => dio.post<Object?>('/auth/otp/request',
          data: captureAny(named: 'data'), options: any(named: 'options'))).captured;
      expect(captured.single, {'phone': '+919876543210'});
    });

    test('verifyOtp parses tokens, user and isNewUser', () async {
      final access = fakeJwt();
      when(() => dio.post<Object?>('/auth/otp/verify', data: any(named: 'data'), options: any(named: 'options')))
          .thenAnswer((_) async => ok({
                'accessToken': access,
                'refreshToken': 'r-1',
                'tokenType': 'Bearer',
                'expiresIn': 900,
                'user': userJson(name: null, vehicleType: null),
                'isNewUser': true,
              }, '/auth/otp/verify'));

      final result = await AuthApi(dio).verifyOtp('+919876543210', '123456');

      expect(result.isNewUser, isTrue);
      expect(result.tokens.accessToken, access);
      expect(result.tokens.accessExpiresAt, isNotNull);
      expect(result.user.needsProfile, isTrue);
    });

    test('429 OTP_RATE_LIMITED keeps retryAfterSeconds', () async {
      when(() => dio.post<Object?>('/auth/otp/request', data: any(named: 'data'), options: any(named: 'options')))
          .thenThrow(httpError(429, 'OTP_RATE_LIMITED', '/auth/otp/request', details: {'retryAfterSeconds': 420}));

      await expectLater(
        AuthApi(dio).requestOtp('+919876543210'),
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiErrorKind.rateLimited)
            .having((e) => e.retryAfterSeconds, 'retryAfter', 420)),
      );
    });
  });

  group('UserApi', () {
    test('me() parses the profile', () async {
      when(() => dio.get<Object?>('/users/me')).thenAnswer((_) async => ok(userJson(), '/users/me'));
      final user = await UserApi(dio).me();
      expect(user.name, 'Aarav');
      expect(user.vehicleType, VehicleType.bike);
      expect(user.needsProfile, isFalse);
    });

    test('updateProfile sends the wire format', () async {
      when(() => dio.put<Object?>('/users/me', data: any(named: 'data')))
          .thenAnswer((_) async => ok(userJson(name: 'Meera', vehicleType: 'CAR'), '/users/me'));

      final user = await UserApi(dio).updateProfile(
          const ProfileUpdate(name: '  Meera ', vehicleType: VehicleType.car, vehicleLabel: ' ', avatarColor: '#43A047'));

      expect(user.vehicleType, VehicleType.car);
      final body = verify(() => dio.put<Object?>('/users/me', data: captureAny(named: 'data'))).captured.single;
      expect(body, {'name': 'Meera', 'vehicleType': 'CAR', 'avatarColor': '#43A047'});
    });

    test('a contract change surfaces as a clear FormatException', () async {
      when(() => dio.get<Object?>('/users/me')).thenAnswer((_) async => ok({'phone': '+91'}, '/users/me'));
      await expectLater(UserApi(dio).me(), throwsA(isA<FormatException>()));
    });
  });
}
