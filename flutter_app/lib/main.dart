import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/api_service.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';

void main() => runApp(
  ChangeNotifierProvider(create: (_) => ApiService(), child: const MyApp())
);

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SubTracker',
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple), useMaterial3: true),
    home: Consumer<ApiService>(
      builder: (_, api, __) => api.token == null ? const LoginScreen() : const DashboardScreen()
    ),
  );
}
