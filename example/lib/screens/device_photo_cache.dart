import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

/// The encoded thumbnails that were prepared for the photo grid. They stay in
/// memory, and in the private cache of this app for the next start.
class DevicePhotoCache {
  DevicePhotoCache._();

  static final Map<String, Uint8List> _bytes = <String, Uint8List>{};
  static bool _changed = false;
  static Future<void>? _restoring;

  static File get _file =>
      File('${Directory.systemTemp.path}/device_photo_thumbnails');

  /// Changes when the photo is edited.
  static String _key(AssetEntity photo, int pixels) =>
      '${photo.id}@${photo.modifiedDateSecond}@$pixels';

  static Uint8List? read(AssetEntity photo, int pixels) =>
      _bytes[_key(photo, pixels)];

  static void write(AssetEntity photo, int pixels, Uint8List bytes) {
    _bytes[_key(photo, pixels)] = bytes;
    _changed = true;
  }

  /// Reads the thumbnails saved by an earlier run, once.
  static Future<void> restore() => _restoring ??= _restore();

  static Future<void> _restore() async {
    try {
      final Uint8List data = await _file.readAsBytes();
      final ByteData numbers = ByteData.sublistView(data);
      final Map<String, Uint8List> saved = <String, Uint8List>{};
      int at = 0;
      Uint8List next() {
        final int start = at + 4;
        at = start + numbers.getUint32(at);
        return Uint8List.sublistView(data, start, at);
      }

      while (at < data.length) {
        saved[utf8.decode(next())] = next();
      }
      _bytes.addAll(saved);
    } on FileSystemException {
      // Nothing saved yet.
    } on RangeError {
      // A damaged file: the thumbnails are made again.
    } on FormatException {
      // As above.
    }
  }

  /// Forgets everything except the thumbnails of [photos] in this size.
  static void keepOnly(List<AssetEntity> photos, int pixels) {
    final Set<String> keys = <String>{
      for (final AssetEntity photo in photos) _key(photo, pixels),
    };
    final int before = _bytes.length;
    _bytes.removeWhere((String key, _) => !keys.contains(key));
    _changed = _changed || _bytes.length != before;
  }

  static Future<void> save() async {
    if (!_changed) return;
    _changed = false;
    final BytesBuilder data = BytesBuilder(copy: false);
    void put(Uint8List bytes) {
      data
        ..add((ByteData(4)..setUint32(0, bytes.length)).buffer.asUint8List())
        ..add(bytes);
    }

    _bytes.forEach((String key, Uint8List bytes) {
      put(utf8.encode(key));
      put(bytes);
    });
    try {
      // The rename never leaves half a file behind.
      final File part = File('${_file.path}.part');
      await part.writeAsBytes(data.takeBytes(), flush: true);
      await part.rename(_file.path);
    } on FileSystemException catch (error) {
      debugPrint('Could not save the thumbnails: $error');
    }
  }
}
