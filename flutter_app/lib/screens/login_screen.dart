import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false, _isLogin = true;

  void _submit() async {
    setState(() => _loading = true);
    final api = context.read<ApiService>();
    final ok = _isLogin 
        ? await api.login(_email.text, _pass.text)
        : await api.register(_email.text, _pass.text);
    if (mounted && !ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Ошибка входа")));
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.subscriptions, size: 80, color: Colors.deepPurple),
          const SizedBox(height: 16),
          const Text("SubTracker", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
          const SizedBox(height: 32),
          TextField(controller: _email, decoration: const InputDecoration(labelText: "Email", border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _pass, decoration: const InputDecoration(labelText: "Пароль", border: OutlineInputBorder()), obscureText: true),
          const SizedBox(height: 24),
          if (_loading) const CircularProgressIndicator()
          else ElevatedButton(onPressed: _submit, child: Text(_isLogin ? "Войти" : "Зарегистрироваться")),
          TextButton(onPressed: () => setState(() => _isLogin = !_isLogin),
            child: Text(_isLogin ? "Нет аккаунта? Регистрация" : "Есть аккаунт? Войти")),
        ]),
      ),
    ),
  );
}
