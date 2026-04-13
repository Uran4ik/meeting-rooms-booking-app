import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  static const String baseUrl = "http://localhost:5000/api";   
  final _storage = const FlutterSecureStorage();

  Future<String?> getToken() async => await _storage.read(key: 'token');
  Future<void> saveToken(String token) async => await _storage.write(key: 'token', value: token);
  Future<void> logout() async => await _storage.delete(key: 'token');

  // POST (для login, register, create booking)
  Future<dynamic> post(String endpoint, Map<String, dynamic> body) async {
    final token = await getToken();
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

  // GET (для rooms и my bookings)
  Future<dynamic> get(String endpoint) async {
    final token = await getToken();
    final res = await http.get(
      Uri.parse('$baseUrl$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );
    return _handleResponse(res);
  }

  // DELETE
  Future<dynamic> delete(String endpoint) async {
    final token = await getToken();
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
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body);        // возвращаем как есть (List или Map)
    } else {
      throw Exception('Ошибка ${res.statusCode}: ${res.body}');
    }
  }
}