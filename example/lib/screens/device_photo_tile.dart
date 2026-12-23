import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';

import 'device_photo_cache.dart';

/// A photo that is sharp from the moment it appears, even during a fast fling,
/// because [prepare] got its thumbnail ready before.
class DevicePhotoTile extends StatelessWidget {
  const DevicePhotoTile({
    super.key,
    required this.photo,
    required this.pixels,
    required this.preparedPixels,
  });

  final AssetEntity photo;

  /// Physical size of the tile.
  final int pixels;

  /// Physical size of the thumbnails that [prepare] reads. A larger tile shows one
  /// of these until its own thumbnail is there.
  final int preparedPixels;

  /// How many photos [prepare] reads one after the other. It handles each such
  /// batch at the same time as the others.
  static const int batchSize = 12;

  /// Reads the thumbnails of [photos] into memory, so that they can be shown at
  /// once when the list gets there.
  static Future<void> prepare(Iterable<AssetEntity> photos, int pixels) =>
      _PhotoThumbnail.prepare(photos, pixels);

  @override
  Widget build(BuildContext context) {
    final _PhotoThumbnail prepared = _PhotoThumbnail(photo, preparedPixels);
    // An [Image] waits for a fast fling to slow down before it loads anything,
    // unless its picture is already on the way.
    prepared.resolve(ImageConfiguration.empty);
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: pixels <= preparedPixels
          ? _image(prepared)
          : _image(
              _PhotoThumbnail(photo, pixels),
              frameBuilder: (_, large, frame, __) =>
                  frame == null ? _image(prepared) : large,
            ),
    );
  }

  Widget _image(ImageProvider provider, {ImageFrameBuilder? frameBuilder}) =>
      Image(
        image: provider,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        frameBuilder: frameBuilder,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
}

/// A square thumbnail of a photo.
@immutable
class _PhotoThumbnail extends ImageProvider<_PhotoThumbnail> {
  const _PhotoThumbnail(this.photo, this.pixels);

  static const MethodChannel _channel = MethodChannel('example/thumbnails');
  static final _NewestFirst _onScreen = _NewestFirst(4);

  final AssetEntity photo;
  final int pixels;

  static Future<void> prepare(Iterable<AssetEntity> photos, int pixels) async {
    final List<_PhotoThumbnail> missing = <_PhotoThumbnail>[
      for (final AssetEntity photo in photos)
        if (DevicePhotoCache.read(photo, pixels) == null)
          _PhotoThumbnail(photo, pixels),
    ];
    await Future.wait(<Future<void>>[
      for (int i = 0; i < missing.length; i += DevicePhotoTile.batchSize)
        _prepareBatch(
          missing.skip(i).take(DevicePhotoTile.batchSize).toList(),
        ),
    ]);
  }

  static Future<void> _prepareBatch(List<_PhotoThumbnail> batch) async {
    final List<Uint8List?>? all;
    if (defaultTargetPlatform == TargetPlatform.android) {
      // One call for many photos: every answer costs time on the UI thread.
      all = await _channel.invokeListMethod<Uint8List?>(
        'loadAll',
        <String, Object>{
          'ids': <String>[for (final item in batch) item.photo.id],
          'side': batch.first.pixels,
        },
      );
    } else {
      all = await Future.wait(batch.map((item) => item._scaleDown()));
    }
    for (int i = 0; i < batch.length; i++) {
      final Uint8List? bytes = all?[i];
      if (bytes != null) {
        DevicePhotoCache.write(batch[i].photo, batch[i].pixels, bytes);
      }
    }
  }

  @override
  Future<_PhotoThumbnail> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_PhotoThumbnail>(this);

  @override
  ImageStreamCompleter loadImage(
          _PhotoThumbnail key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(_load(decode));

  Future<ImageInfo> _load(ImageDecoderCallback decode) async {
    final Uint8List? bytes =
        DevicePhotoCache.read(photo, pixels) ?? await _onScreen.run(_readBytes);
    if (bytes == null) {
      // Lets a later build try again.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      throw StateError('No thumbnail for photo ${photo.id}');
    }
    final ui.Codec codec =
        await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    final ui.FrameInfo frame = await codec.getNextFrame();
    codec.dispose();
    return ImageInfo(image: frame.image);
  }

  Future<Uint8List?> _readBytes() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final Uint8List? bytes = await _channel.invokeMethod<Uint8List>(
        'load',
        <String, Object>{'id': photo.id, 'side': pixels},
      );
      if (bytes != null) return bytes;
    }
    return _scaleDown();
  }

  Future<Uint8List?> _scaleDown() =>
      photo.thumbnailDataWithSize(ThumbnailSize.square(pixels));

  @override
  bool operator ==(Object other) =>
      other is _PhotoThumbnail &&
      other.photo.id == photo.id &&
      other.photo.modifiedDateSecond == photo.modifiedDateSecond &&
      other.pixels == pixels;

  @override
  int get hashCode => Object.hash(photo.id, pixels);
}

/// Runs a few tasks at a time and starts the newest one first, so the photos on
/// screen do not wait for those that were scrolled past.
class _NewestFirst {
  _NewestFirst(this.limit);

  final int limit;
  final List<Completer<void>> _waiting = <Completer<void>>[];
  int _running = 0;

  Future<T> run<T>(Future<T> Function() task) async {
    if (_running >= limit) {
      final Completer<void> turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    } else {
      _running++;
    }
    try {
      return await task();
    } finally {
      if (_waiting.isEmpty) {
        _running--;
      } else {
        // Hands its place to the newest task.
        _waiting.removeLast().complete();
      }
    }
  }
}
