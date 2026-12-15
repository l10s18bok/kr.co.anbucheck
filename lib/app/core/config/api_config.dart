/// API 서버 설정
class ApiConfig {
  /// Android 에뮬레이터: 10.0.2.2
  /// iOS 시뮬레이터: localhost
  /// 실기기: Mac의 로컬 IP (예: 192.168.0.x)
  ///
  /// 시험용 서버에 붙일 때는 코드를 고치지 말고 실행할 때만 넘긴다:
  /// `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8787`
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://web-production-43beb.up.railway.app',
  );
}
