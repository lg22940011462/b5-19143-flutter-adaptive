import 'dart:convert';
import 'dart:io';

import '../contract.dart';

class _IoTransport implements HarborTransport {
  _IoTransport(this.baseUrl);

  final String baseUrl;
  final HttpClient _client = HttpClient()..connectionTimeout = const Duration(seconds: 5);

  @override
  Future<HarborResponse> send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    String? body,
  }) async {
    Future<HarborResponse> exchange() async {
      final request = await _client.openUrl(method, Uri.parse('$baseUrl$path'));
      headers.forEach(request.headers.set);
      if (body != null) request.add(utf8.encode(body));
      final response = await request.close();
      return HarborResponse(response.statusCode, await utf8.decodeStream(response));
    }

    return exchange().timeout(const Duration(seconds: 5));
  }
}

HarborTransport createPlatformTransport(String baseUrl) => _IoTransport(baseUrl);
