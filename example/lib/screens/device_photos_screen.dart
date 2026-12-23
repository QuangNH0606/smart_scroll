import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:math' as math;
import 'dart:ui' show FramePhase;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:smart_scroll/smart_scroll.dart';

import 'device_photo_cache.dart';
import 'device_photo_tile.dart';

/// The photo library of this device as a grid. See [DevicePhotoTile] for how the
/// photos stay sharp during a fast fling.
///
/// The app bar reports how many screen refreshes of the last scroll got a new frame
/// in time, counting both slow frames and refreshes without any frame.
/// Use a profile or release build: debug builds are always slow.
class DevicePhotosScreen extends StatefulWidget {
  const DevicePhotosScreen({super.key});

  @override
  State<DevicePhotosScreen> createState() => _DevicePhotosScreenState();
}

class _DevicePhotosScreenState extends State<DevicePhotosScreen> {
  static const int _pageSize = 90;
  static const double _gap = 2;

  /// Keeps the thumbnails of a huge library from filling the memory.
  static const int _maxAheadBytes = 32 << 20;

  final List<AssetEntity> _photos = <AssetEntity>[];

  /// The library from its start, as far as its thumbnails are ready or on the way.
  List<AssetEntity> _ahead = <AssetEntity>[];
  final ValueNotifier<String> _smoothness = ValueNotifier<String>('');
  final List<FrameTiming> _frames = <FrameTiming>[];

  /// Start of the current scroll, on the clock that [FrameTiming] uses.
  int _scrollStart = 0;
  bool _scrolling = false;

  AssetPathEntity? _album;
  int _total = 0;
  int _columns = 3;
  bool _loading = true;
  bool _denied = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_frames.addAll);
    _reload();
  }

  @override
  void dispose() {
    unawaited(DevicePhotoCache.save());
    SchedulerBinding.instance.removeTimingsCallback(_frames.addAll);
    _smoothness.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final PermissionState permission =
          await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          androidPermission: AndroidPermission(
            type: RequestType.image,
            mediaLocation: false,
          ),
        ),
      );
      await DevicePhotoCache.restore();
      AssetPathEntity? album;
      int total = 0;
      List<AssetEntity> first = const <AssetEntity>[];
      if (permission.hasAccess) {
        final List<AssetPathEntity> albums =
            await PhotoManager.getAssetPathList(
          type: RequestType.image,
          onlyAll: true,
        );
        if (albums.isNotEmpty) {
          album = albums.first;
          total = await album.assetCountAsync;
          first = await album.getAssetListPaged(page: 0, size: _pageSize);
        }
      }
      if (!mounted) return;
      setState(() {
        _denied = !permission.hasAccess;
        _error = null;
        _album = album;
        _total = total;
        _photos
          ..clear()
          ..addAll(first);
      });
      if (album != null) unawaited(_prepareAhead(album, first));
    } catch (error) {
      if (!mounted) return;
      // Lets the header report a failed refresh; the first load shows the error.
      if (_photos.isNotEmpty) rethrow;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Gets the thumbnails of the library ready while the user looks around.
  Future<void> _prepareAhead(
    AssetPathEntity album,
    List<AssetEntity> first,
  ) async {
    final List<AssetEntity> ahead = _ahead = List<AssetEntity>.of(first);
    // The same for every number of columns, so that they are prepared only once.
    final int pixels = _cellPixels(3);
    List<AssetEntity> next = first;
    int bytes = 0;
    try {
      while (next.isNotEmpty) {
        for (int done = 0; done < next.length;) {
          // Leaves the processor to the list while it moves.
          final int count = DevicePhotoTile.batchSize * (_scrolling ? 1 : 3);
          await DevicePhotoTile.prepare(
            next.skip(done).take(count),
            pixels,
          );
          done += count;
          // A refresh starts over with a new list.
          if (!mounted || !identical(ahead, _ahead)) return;
        }
        for (final AssetEntity photo in next) {
          bytes += DevicePhotoCache.read(photo, pixels)?.length ?? 0;
        }
        if (ahead.length >= _total || bytes >= _maxAheadBytes) {
          DevicePhotoCache.keepOnly(ahead, pixels);
          await DevicePhotoCache.save();
          return;
        }
        next = await album.getAssetListRange(
          start: ahead.length,
          end: ahead.length + _pageSize,
        );
        ahead.addAll(next);
      }
    } catch (error) {
      // Tiles still load their own thumbnail.
      debugPrint('Could not prepare thumbnails: $error');
    }
  }

  Future<bool> _loadMore() async {
    final AssetPathEntity? album = _album;
    if (album == null || _photos.length >= _total) return false;
    final int start = _photos.length;
    final int end = math.min(start + _pageSize, _total);
    final List<AssetEntity> page = _ahead.length >= end
        ? _ahead.sublist(start, end)
        : await album.getAssetListRange(start: start, end: end);
    if (!mounted) return false;
    setState(() => _photos.addAll(page));
    return page.isNotEmpty && _photos.length < _total;
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification) {
      _frames.clear();
      _scrollStart = Timeline.now;
      _scrolling = true;
    } else if (notification is ScrollEndNotification) {
      final int start = _scrollStart;
      final int end = Timeline.now;
      _scrolling = false;
      // Timings arrive in batches, up to a second after the frame.
      Future<void>.delayed(
        const Duration(milliseconds: 1100),
        () => _report(start, end),
      );
    }
    return false;
  }

  void _report(int start, int end) {
    // A newer scroll reports for itself.
    if (!mounted || start != _scrollStart) return;
    // Photos that appear after the list stopped are not part of the scroll.
    final List<int> vsyncs = <int>[];
    final List<FrameTiming> frames = <FrameTiming>[];
    for (final FrameTiming frame in _frames) {
      final int vsync = frame.timestampInMicroseconds(FramePhase.vsyncStart);
      if (vsync >= start && vsync <= end) {
        vsyncs.add(vsync);
        frames.add(frame);
      }
    }
    if (frames.length < 30) return;
    final double hz = View.of(context).display.refreshRate;
    final int budget = (1000000 / hz).round();
    final int slow = frames
        .where((FrameTiming f) =>
            f.buildDuration.inMicroseconds > budget ||
            f.rasterDuration.inMicroseconds > budget)
        .length;
    int skipped = 0;
    for (int i = 1; i < vsyncs.length; i++) {
      final int gap = vsyncs[i] - vsyncs[i - 1];
      skipped += math.max(0, (gap / budget).round() - 1);
    }
    final double late =
        math.min(1, (slow + skipped) / (frames.length + skipped));
    _smoothness.value = '${hz.round()} Hz · '
        '${(100 - late * 100).toStringAsFixed(1)}% on time';
  }

  Widget _message(BuildContext context, String text, {Widget? action}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 12), action],
          ],
        ),
      ),
    );
  }

  /// Physical size of a photo in a grid with this many columns.
  int _cellPixels(int columns) {
    final double cell =
        (MediaQuery.sizeOf(context).width - _gap * (columns - 1)) / columns;
    return (cell * MediaQuery.devicePixelRatioOf(context)).ceil();
  }

  @override
  Widget build(BuildContext context) {
    final int pixels = _cellPixels(_columns);
    final int preparedPixels = _cellPixels(3);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Device Photos'),
            ValueListenableBuilder<String>(
              valueListenable: _smoothness,
              builder: (context, text, _) => Text(
                text.isEmpty ? '$_total photos' : '$_total photos · $text',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () =>
                setState(() => _columns = _columns == 4 ? 2 : _columns + 1),
            child: Text('$_columns columns'),
          ),
        ],
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: SmartScroll.async(
          onAsyncRefresh: _reload,
          onAsyncLoading: _loadMore,
          isInitialLoading: _loading,
          initialLoadingBuilder: (_) =>
              const Center(child: CircularProgressIndicator()),
          initialError: _photos.isEmpty ? _error : null,
          initialErrorBuilder: (context, _) =>
              _message(context, 'Could not read the photo library.'),
          isEmpty: _photos.isEmpty,
          emptyBuilder: (context) => _denied
              ? _message(
                  context,
                  'Allow access to photos, then pull down to reload.',
                  action: const FilledButton(
                    onPressed: PhotoManager.openSetting,
                    child: Text('Open settings'),
                  ),
                )
              : _message(context, 'No photos on this device.'),
          child: GridView.builder(
            // Decodes the photos one screen ahead.
            cacheExtent: MediaQuery.sizeOf(context).height,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _columns,
              mainAxisSpacing: _gap,
              crossAxisSpacing: _gap,
            ),
            itemCount: _photos.length,
            itemBuilder: (context, index) => DevicePhotoTile(
              photo: _photos[index],
              pixels: pixels,
              preparedPixels: preparedPixels,
            ),
          ),
        ),
      ),
    );
  }
}
