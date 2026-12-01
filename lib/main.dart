import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app_theme.dart';
import 'routes/app_router.dart';
import 'view_models/auth/auth_view_model.dart';

Future<void> main() async {
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();

  // Pulihkan sesi (token + data pengguna tersimpan) sebelum aplikasi tampil,
  // supaya router langsung tahu harus ke /login atau ke dashboard peran.
  final auth = AuthViewModel();
  await auth.restoreSession();

  // Router dibuat sekali, dengan mendengarkan perubahan status login.
  final router = createRouter(auth);

  runApp(
    ChangeNotifierProvider.value(
      value: auth,
      child: App(router: router),
    ),
  );
}

class App extends StatelessWidget {
  final GoRouter router;
  const App({super.key, required this.router});

  @override
  Widget build(BuildContext context) {
    // ToastificationWrapper wajib membungkus MaterialApp agar toast bisa tampil
    // di mana saja (dipanggil lewat views/partials/notifier.dart).
    return ToastificationWrapper(
      child: MaterialApp.router(
        title: 'Praktik Bidan Rom',
        debugShowCheckedModeBanner: false,
        routerConfig: router,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.light,
      ),
    );
  }
}