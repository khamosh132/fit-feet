import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/settings.dart';
import 'data/db.dart';
import 'services/reminders.dart';
import 'ui/screens/onboarding.dart';
import 'ui/screens/shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Settings.load();
  await DB.open();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const FitFeetApp());
  // Reminders don't need to block the first frame.
  Reminders.apply().catchError((_) {});
}

class FitFeetApp extends StatelessWidget {
  const FitFeetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Settings.I,
      builder: (context, _) => MaterialApp(
        title: 'Fit Feet',
        debugShowCheckedModeBanner: false,
        themeMode: Settings.I.themeMode,
        theme: buildTheme(FFColors.light),
        darkTheme: buildTheme(FFColors.dark),
        themeAnimationDuration: const Duration(milliseconds: 350),
        home: Settings.I.onboarded ? const Shell() : const Onboarding(),
      ),
    );
  }
}
