import 'package:flutter_test/flutter_test.dart';
import 'package:sri_lanka_travel_planner/core/config/app_config.dart';

void main() {
  test('uses the deployed API by default', () {
    expect(
      AppConfig.defaultApiBaseUrl,
      'https://sri-lanka-smart-travel-planner-back.vercel.app/api',
    );
  });
}
