import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api.dart';
import 'core/config.dart';
import 'core/session.dart';
import 'core/theme.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/client/client_home.dart';
import 'screens/employee/employee_home.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_CA');
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(baseUrl: AppConfig.apiUrl);
  final session = Session(api, prefs);
  await session.restore();
  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<Session>.value(value: session),
      ],
      child: const KgdApp(),
    ),
  );
}

class KgdApp extends StatelessWidget {
  const KgdApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ménage KGD',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      locale: const Locale('fr', 'CA'),
      supportedLocales: const [Locale('fr', 'CA'), Locale('fr')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _RootGate(),
    );
  }
}

/// Aiguille l'utilisateur vers l'espace correspondant à son rôle.
class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<Session>().user;
    if (user == null) return const LoginScreen();
    if (user.isAdmin) return const AdminShell();
    if (user.isEmploye) return const EmployeeHome();
    return const ClientHome();
  }
}
