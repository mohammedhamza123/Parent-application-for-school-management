import '../domain/models/parent_models.dart';
import '../../../core/network/api_client.dart';

class ParentRepository {
  ParentRepository(this.client);

  final ApiClient client;

  Future<String> login({
    required String username,
    required String password,
  }) async {
    final response = await client.post(
      '/auth/login',
      body: {'username': username, 'password': password},
    );
    return response['access_token'] as String;
  }

  Future<ParentOverview> loadOverview({required String token}) async {
    final response = await client.get('/parents/me/overview', token: token);
    return ParentOverview.fromJson(response);
  }

  Future<ParentWalletInfo> updateDailyLimit({
    required String token,
    required double? dailySpendingLimit,
  }) async {
    final response = await client.put(
      '/parents/me/daily-limit',
      token: token,
      body: {'daily_spending_limit': dailySpendingLimit},
    );
    return ParentWalletInfo.fromJson(response);
  }

  Future<void> updateDeviceToken({
    required String token,
    required String deviceToken,
  }) async {
    await client.post(
      '/parents/me/device-token',
      token: token,
      body: {'device_token': deviceToken},
    );
  }

  Future<void> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  }) async {
    await client.post(
      '/parents/me/change-password',
      token: token,
      body: {'current_password': currentPassword, 'new_password': newPassword},
    );
  }
}
