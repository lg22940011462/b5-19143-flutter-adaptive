import 'app.dart';
import 'data/http_transport_stub.dart'
    if (dart.library.js_interop) 'data/http_transport_web.dart';
import 'data/web_storage_stub.dart'
    if (dart.library.js_interop) 'data/web_storage_web.dart';
import 'ui/material.dart';

const String _harborUrl =
    String.fromEnvironment('HARBOR_URL', defaultValue: 'http://127.0.0.1:8787');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(buildHarborApp(
    store: createPlatformStore(),
    transport: createPlatformTransport(_harborUrl),
  ));
}
