import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:menage_kgd/core/api.dart';
import 'package:menage_kgd/core/session.dart';
import 'package:menage_kgd/main.dart';

void main() {
  testWidgets('l’application ouvre la connexion sans session', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(baseUrl: 'http://localhost/api');
    final session = Session(api, prefs)..loading = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider<Session>.value(value: session),
        ],
        child: const KgdApp(),
      ),
    );

    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });
}
