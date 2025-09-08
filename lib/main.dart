// lib/main.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'pages/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final state = AppState();
  await state.load();

  runApp(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: const BupiApp(),
    ),
  );
}

class BupiApp extends StatelessWidget {
  const BupiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'B.UPI v0',
      debugShowCheckedModeBanner: true,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.orange),
      home: const HomePage(),
    );
  }
}
