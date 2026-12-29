/// Public seams shared by the app and its callers (entry points, tests).
library;

/// Synchronous string storage: `localStorage` on web, a file elsewhere.
abstract class KeyValueStore {
  String? read(String key);
  void write(String key, String value);
}

/// Storage key that holds the whole app document (schema v2 or v3 JSON).
const String storeKey = 'harbor.store';

class HarborResponse {
  const HarborResponse(this.status, [this.body = '']);
  final int status;
  final String body;
}

/// Network seam. Implementations throw when no response arrives.
abstract class HarborTransport {
  Future<HarborResponse> send(
    String method,
    String path, {
    Map<String, String> headers,
    String? body,
  });
}
