/// URL de l'API. Surchargeable à la compilation :
///   flutter run -d chrome --dart-define=API_URL=http://localhost:3000/api
///   flutter run -d <émulateur Android> --dart-define=API_URL=http://10.0.2.2:3000/api
class AppConfig {
  static const String apiUrl =
      String.fromEnvironment('API_URL', defaultValue: 'http://localhost:3000/api');
}
