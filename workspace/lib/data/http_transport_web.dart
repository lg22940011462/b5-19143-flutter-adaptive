import 'dart:js_interop';

import '../contract.dart';

@JS('fetch')
external JSPromise<_Response> _fetch(String url, _Init init);

extension type _Init._(JSObject _) implements JSObject {
  external factory _Init({String method, JSAny? headers, String? body});
}

extension type _Response._(JSObject _) implements JSObject {
  external int get status;
  external JSPromise<JSString> text();
}

class _FetchTransport implements HarborTransport {
  _FetchTransport(this.baseUrl);

  final String baseUrl;

  @override
  Future<HarborResponse> send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    String? body,
  }) async {
    Future<HarborResponse> exchange() async {
      final init = _Init(method: method, headers: headers.jsify(), body: body);
      final response = await _fetch('$baseUrl$path', init).toDart;
      return HarborResponse(response.status, (await response.text().toDart).toDart);
    }

    return exchange().timeout(const Duration(seconds: 5));
  }
}

HarborTransport createPlatformTransport(String baseUrl) => _FetchTransport(baseUrl);
