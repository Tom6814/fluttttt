import 'dart:convert';

import 'package:http/http.dart' as http;

class BiuApi {
  BiuApi({http.Client? client, String? origin})
      : _client = client ?? http.Client(),
        _origin = origin;

  final http.Client _client;
  final String? _origin;

  static const Duration requestTimeout = Duration(seconds: 45);

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = _origin ?? Uri.base.origin;
    final u = Uri.parse('$base/$path');
    return query == null ? u : u.replace(queryParameters: query);
  }

  String getProxyUrl(String url) {
    return _uri('api/picsive/proxy/image/', {'url': url}).toString();
  }

  Future<Map<String, dynamic>> getJson(String path,
      {Map<String, String>? query}) async {
    final resp = await _client.get(_uri(path, query)).timeout(requestTimeout);
    return _decode(resp);
  }

  Future<Map<String, dynamic>> postForm(String path,
      {required Map<String, String> body}) async {
    final uri = _uri(path);
    final resp = await _client.post(
      uri,
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: body,
    ).timeout(requestTimeout);
    return _decode(resp);
  }

  Map<String, dynamic> _decode(http.Response resp) {
    final text = utf8.decode(resp.bodyBytes);
    final obj = jsonDecode(text);
    if (obj is Map<String, dynamic>) return obj;
    return {'code': 0, 'msg': 'invalid response'};
  }
}
