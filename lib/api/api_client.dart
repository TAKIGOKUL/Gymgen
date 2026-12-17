import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

/// Talks to the GymGen server (server/). The base URL comes from
/// `--dart-define-from-file=env/<name>.json` with `{"API_URL": "https://…"}`.
class ApiClient {
  ApiClient({String? base, http.Client? client, this.auth}) : base = base ?? const String.fromEnvironment('API_URL'), _c = client ?? http.Client();

  final String base;
  final http.Client _c;

  /// `Cookie` for a signed-in person, or `Desk <token>` for the desk tablet.
  Map<String, String> Function()? auth;

  bool get configured => base.isNotEmpty;

  static const _uuid = Uuid();

  /// A fresh key for one money write; send the same key again on retry.
  static String idempotencyKey() => _uuid.v4();

  Future<Map<String, dynamic>> post(String path, [Object? body, Map<String, String> headers = const {}]) => _send('POST', path, body, headers);
  Future<Map<String, dynamic>> put(String path, [Object? body]) => _send('PUT', path, body, const {});

  Future<Map<String, dynamic>> _send(String method, String path, Object? body, Map<String, String> extra) async {
    if (!configured) throw const ApiError(0, 'offline');
    final r = http.Request(method, Uri.parse('$base$path'))
      ..headers.addAll({'content-type': 'application/json', ...?auth?.call(), ...extra})
      ..body = jsonEncode(body ?? {});
    final res = await http.Response.fromStream(await _c.send(r).timeout(const Duration(seconds: 15)));
    Map<String, dynamic> json;
    try {
      json = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body) as Map<String, dynamic>;
    } on FormatException {
      // A proxy or crash page is not JSON: report the status, not "offline".
      if (res.statusCode >= 400) throw ApiError(res.statusCode, 'failed');
      rethrow;
    }
    if (res.statusCode >= 400) throw ApiError(res.statusCode, (json['error'] ?? 'failed').toString());
    return json;
  }
}

class ApiError implements Exception {
  const ApiError(this.status, this.code);
  final int status;
  final String code;
  @override
  String toString() => 'ApiError($status, $code)';
}
