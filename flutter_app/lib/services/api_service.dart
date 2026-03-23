import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiService extends ChangeNotifier {
  final _dio = Dio(BaseOptions(baseUrl: "http://localhost:8000"));
  final _storage = const FlutterSecureStorage();
  String? token;
  List<dynamic> subs = [];
  Map<String, dynamic> analytics = {};

  // Конструктор
  ApiService() {
    _loadToken();
  }

  // Загрузка токена при старте
  Future<void> _loadToken() async {
    token = await _storage.read(key: "token");
    if (token != null) {
      _dio.options.headers["Authorization"] = "Bearer $token";
      await fetchSubs();
    }
    notifyListeners();
  }

  // Вход
  Future<bool> login(String email, String password) async {
    try {
      final r = await _dio.post("/login", data: {"email": email, "password": password});
      token = r.data["token"];
      await _storage.write(key: "token", value: token);
      _dio.options.headers["Authorization"] = "Bearer $token";
      await fetchSubs();
      notifyListeners();
      return true;
    } catch (e) {
      print("Login error: $e");
      return false;
    }
  }

  // Регистрация
  Future<bool> register(String email, String password) async {
    try {
      final r = await _dio.post("/register", data: {"email": email, "password": password});
      token = r.data["token"];
      await _storage.write(key: "token", value: token);
      _dio.options.headers["Authorization"] = "Bearer $token";
      notifyListeners();
      return true;
    } catch (e) {
      print("Register error: $e");
      return false;
    }
  }

  // Выход
  Future<void> logout() async {
    await _storage.delete(key: "token");
    token = null;
    subs = [];
    analytics = {};
    notifyListeners();
  }

  // Получить список подписок
  Future<void> fetchSubs() async {
    try {
      final r = await _dio.get("/subscriptions");
      subs = r.data;
      notifyListeners();
    } catch (e) {
      print("Fetch subs error: $e");
    }
  }

  // Добавить подписку
  Future<void> addSub(Map<String, dynamic> data) async {
    await _dio.post("/subscriptions", data: data);
    await fetchSubs();
  }

  // ✅ Обновить подписку (исправлено!)
  Future<void> updateSub(int id, Map<String, dynamic> data) async {
    await _dio.put("/subscriptions/$id", data: data);
    await fetchSubs();
  }

  // Удалить подписку
  Future<void> deleteSub(int id) async {
    await _dio.delete("/subscriptions/$id");
    await fetchSubs();
  }

  // Получить аналитику
  Future<void> fetchAnalytics() async {
    try {
      final r = await _dio.get("/analytics");
      analytics = r.data;
      notifyListeners();
    } catch (e) {
      print("Fetch analytics error: $e");
    }
  }
}
