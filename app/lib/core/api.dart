import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.status, this.message, {this.details});
  final int status;
  final String message;
  final dynamic details;

  /// Messages de validation détaillés (champ : message), le cas échéant.
  List<String> get detailLines {
    final d = details;
    if (d is List) {
      return d.map((e) {
        if (e is Map && e['message'] != null) {
          final champ = e['champ'];
          return champ != null && '$champ'.isNotEmpty ? '$champ : ${e['message']}' : '${e['message']}';
        }
        return '$e';
      }).toList();
    }
    return const [];
  }

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({required this.baseUrl});

  final String baseUrl;
  String? token;
  void Function()? onUnauthorized;
  final http.Client _http = http.Client();

  Future<dynamic> get(String path, {Map<String, String>? query}) => _send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body: body ?? const {});
  Future<dynamic> put(String path, Object body) => _send('PUT', path, body: body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path, {Map<String, String>? query, Object? body}) async {
    var uri = Uri.parse('$baseUrl$path');
    if (query != null && query.isNotEmpty) uri = uri.replace(queryParameters: query);

    final req = http.Request(method, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) req.body = jsonEncode(body);

    http.Response res;
    try {
      final streamed = await _http.send(req).timeout(const Duration(seconds: 20));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException(0, 'Le serveur met trop de temps à répondre. Réessayez.');
    } catch (_) {
      throw ApiException(0, 'Impossible de joindre le serveur. Vérifiez votre connexion.');
    }

    dynamic data;
    if (res.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        data = null;
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return data;

    if (res.statusCode == 401 && token != null && path != '/auth/login') {
      onUnauthorized?.call();
    }
    String message = 'Une erreur est survenue (${res.statusCode}).';
    dynamic details;
    if (data is Map) {
      if (data['erreur'] is String) message = data['erreur'] as String;
      details = data['details'];
    }
    throw ApiException(res.statusCode, message, details: details);
  }
}
