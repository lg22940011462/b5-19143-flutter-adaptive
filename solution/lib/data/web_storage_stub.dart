import 'dart:io';

import '../contract.dart';

/// Native platforms: one file per key in the app's temporary directory.
/// (A production build would use the documents directory via a plugin; this
/// project takes no external packages.)
class _FileStore implements KeyValueStore {
  final Directory _dir = Directory('${Directory.systemTemp.path}/tide_ferry');

  File _file(String key) => File('${_dir.path}/$key.json');

  @override
  String? read(String key) {
    final file = _file(key);
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  @override
  void write(String key, String value) {
    _dir.createSync(recursive: true);
    final next = File('${_file(key).path}.next')..writeAsStringSync(value, flush: true);
    next.renameSync(_file(key).path);
  }
}

KeyValueStore createPlatformStore() => _FileStore();
