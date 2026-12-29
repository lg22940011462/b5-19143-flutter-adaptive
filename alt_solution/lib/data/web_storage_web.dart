import 'dart:js_interop';

import '../contract.dart';

@JS('window.localStorage')
external _Storage get _localStorage;

extension type _Storage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

class _BrowserStore implements KeyValueStore {
  @override
  String? read(String key) => _localStorage.getItem(key);

  @override
  void write(String key, String value) => _localStorage.setItem(key, value);
}

KeyValueStore createPlatformStore() => _BrowserStore();
