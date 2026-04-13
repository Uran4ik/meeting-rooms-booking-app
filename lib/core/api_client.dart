import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:io';  // ✅ Добавьте этот импорт

class ApiClient {
  // ✅ Автоматически определяем правильный URL в зависимости от платформы
  static String get baseUrl {
    if (Platform.isAndroid) {
      return "http://10.0.2.2:5000/api";  // Для Android эмулятора
    } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return "http://localhost:5000/api";  // Для десктопа
    } else {
      return "http://localhost:5000/api";  // Для iOS и web
    }
  }
  
  final _storage = const FlutterSecureStorage();

  Future<String?> getToken() async => await _storage.read(key: 'token');
  Future<void> saveToken(String token) async => await _storage.write(key: 'token', value: token);
  Future<void> logout() async => await _storage.delete(key: 'token');

  Future<dynamic> post(String endpoint, Map<String, dynamic> body) async {
    final token = await getToken();
    print('POST $baseUrl$endpoint');  // Для отладки
    print('Body: $body');
    
    final res = await http.post(
      Uri.parse('$baseUrl$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );
    return _handleResponse(res);
  }

  Future<dynamic> get(String endpoint) async {
    final token = await getToken();
    print('GET $baseUrl$endpoint');  // Для отладки
    
    final res = await http.get(
      Uri.parse('$baseUrl$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );
    return _handleResponse(res);
  }

  Future<dynamic> delete(String endpoint) async {
    final token = await getToken();
    print('DELETE $baseUrl$endpoint');  // Для отладки
    
    final res = await http.delete(
      Uri.parse('$baseUrl$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );
    return _handleResponse(res);
  }

  dynamic _handleResponse(http.Response res) {
    print('Response status: ${res.statusCode}');
    print('Response body: ${res.body}');
    
    final body = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    } else {
      throw Exception(body['message'] ?? 'Ошибка ${res.statusCode}');
    }
  }
}