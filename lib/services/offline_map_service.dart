import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:offline_state_maps/utils/download_manager.dart';
import 'package:path_provider/path_provider.dart';

import '../models/state_map.dart';

class OfflineMapService {
  static const apiBase = String.fromEnvironment(
    'MAP_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: apiBase,
      connectTimeout: const Duration(seconds: 90),
      receiveTimeout: const Duration(minutes: 30),
      followRedirects: true,
      maxRedirects: 5,
    ),
  );

  static const glyphRanges = <int>[0, 256, 512, 768, 1024, 3328, 8192];

  static const fontStack = 'Noto Sans Regular';

  String? _activeTaskId;
  // Resolve both absolute R2 URLs and relative backend URLs.
  String resolveUrl(String path) {
    return Uri.parse(apiBase).resolve(path).toString();
  }

  // Offline storage directory.
  Future<Directory> get root async {
    final documents = await getApplicationDocumentsDirectory();

    final dir = Directory('${documents.path}/offline_maps');

    await dir.create(recursive: true);
    return dir;
  }

  // Local MBTiles file.
  Future<File> mapFile(String id) async {
    final dir = await root;
    return File('${dir.path}/$id.mbtiles');
  }

  // Fetch available maps from Render backend.
  Future<List<StateMap>> fetchAvailable() async {
    final url = resolveUrl('/api/states');

    debugPrint('State API: $url');

    final response = await _dio.get(url);

    debugPrint('State API response: ${response.data}');

    final data = response.data;

    if (data is! List) {
      throw const FormatException('Invalid state list response');
    }

    return data
        .map((v) => StateMap.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
  }

  // Load previously downloaded maps.
  Future<List<StateMap>> loadInstalled() async {
    final dir = await root;
    final catalog = File('${dir.path}/installed.json');

    if (!await catalog.exists()) return [];

    try {
      final decoded = jsonDecode(await catalog.readAsString()) as List<dynamic>;

      final installed = <StateMap>[];

      for (final value in decoded) {
        try {
          final entry = StateMap.fromJson(
            Map<String, dynamic>.from(value as Map),
          );

          final file = await mapFile(entry.id);

          if (await file.exists() && await file.length() == entry.sizeBytes) {
            installed.add(entry);
          }
        } catch (e) {
          debugPrint('Invalid installed map entry: $e');
        }
      }

      return installed;
    } catch (e) {
      debugPrint('Load installed maps error: $e');
      return [];
    }
  }

  // Save installed map metadata.
  Future<void> saveInstalled(List<StateMap> installed) async {
    final dir = await root;
    final catalog = File('${dir.path}/installed.json');
    final temp = File('${catalog.path}.tmp');

    await temp.writeAsString(
      jsonEncode(installed.map((e) => e.toJson()).toList()),
      flush: true,
    );

    await temp.rename(catalog.path);
  }

  // Download required offline fonts.
  Future<void> ensureOfflineGlyphs({
    CancelToken? cancelToken,
    void Function(double progress)? onProgress,
  }) async {
    final dir = await root;

    final fontDir = Directory('${dir.path}/glyphs/$fontStack');

    await fontDir.create(recursive: true);

    for (int i = 0; i < glyphRanges.length; i++) {
      _checkCancellation(cancelToken);

      final start = glyphRanges[i];
      final range = '$start-${start + 255}.pbf';

      final file = File('${fontDir.path}/$range');
      final temp = File('${file.path}.part');

      // Reuse previously downloaded fonts.
      if (await file.exists() && await file.length() > 0) {
        onProgress?.call((i + 1) / glyphRanges.length);
        continue;
      }

      final url = resolveUrl(
        '/glyphs/${Uri.encodeComponent(fontStack)}/$range',
      );

      debugPrint('Downloading glyph: $url');

      try {
        await _dio.download(
          url,
          temp.path,
          cancelToken: cancelToken,
          deleteOnError: true,
          options: Options(followRedirects: true, maxRedirects: 5),
        );

        if (!await temp.exists() || await temp.length() == 0) {
          throw StateError('Empty glyph file: $range');
        }

        await temp.rename(file.path);

        onProgress?.call((i + 1) / glyphRanges.length);
      } catch (e) {
        if (await temp.exists()) {
          await temp.delete();
        }

        debugPrint('Glyph download failed: $url');
        rethrow;
      }
    }
  }

  // Download MBTiles directly from Cloudflare R2.
  Future<File> downloadState(
    StateMap state, {
    required void Function(double progress) onProgress,
    void Function(String status)? onStatus,
    CancelToken? cancelToken,
  }) async {
    if (state.sizeBytes <= 0) {
      throw StateError('Invalid map file size');
    }

    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(state.sha256)) {
      throw StateError('Invalid SHA-256 checksum');
    }

    if (state.downloadPath.isEmpty) {
      throw StateError('Map download URL is missing');
    }

    onStatus?.call('Preparing offline fonts');

    await ensureOfflineGlyphs(
      cancelToken: cancelToken,
      onProgress: (p) => onProgress(p * 0.05),
    );

    _checkCancellation(cancelToken);

    final destination = await mapFile(state.id);
    final temp = File('${destination.path}.part');

    final downloadUrl = resolveUrl(state.downloadPath);

    try {
      onStatus?.call('Starting background download');

      await _downloadLargeFile(
        url: downloadUrl,
        file: temp,
        cancelToken: cancelToken,
        onStatus: onStatus,
        onProgress: (p) {
          onProgress(0.05 + (p * 0.90));
        },
      );

      _checkCancellation(cancelToken);

      onStatus?.call('Verifying file size');

      final actualSize = await temp.length();

      if (actualSize != state.sizeBytes) {
        throw StateError(
          'File size mismatch. '
          'Expected ${state.sizeBytes}, '
          'received $actualSize',
        );
      }

      onStatus?.call('Verifying SHA-256');

      final actualHash = (await sha256.bind(temp.openRead()).first).toString();

      if (actualHash.toLowerCase() != state.sha256.toLowerCase()) {
        throw StateError('SHA-256 verification failed');
      }

      _checkCancellation(cancelToken);

      onStatus?.call('Installing offline map');

      final installedFile = await temp.rename(destination.path);

      onProgress(1.0);

      return installedFile;
    } catch (e, stackTrace) {
      debugPrint('Background map download failed: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (await temp.exists()) {
        await temp.delete();
      }

      rethrow;
    }
  }

  Future<void> _downloadLargeFile({
    required String url,
    required File file,
    required void Function(double progress) onProgress,
    void Function(String status)? onStatus,
    CancelToken? cancelToken,
  }) async {
    _checkCancellation(cancelToken);

    bool active = true;

    try {
      final result = await DownloadManager.instance.download(
        url: url,
        fileName: file.uri.pathSegments.last,
        directory: 'offline_maps',
        baseDirectory: BaseDirectory.applicationDocuments,

        headers: {'Accept-Encoding': 'identity'},

        allowPause: true,
        requiresWiFi: false,
        retries: 5,

        onTaskCreated: (taskId) {
          _activeTaskId = taskId;

          // Cancel native download when Dio cancellation occurs.
          cancelToken?.whenCancel.then((_) async {
            if (active) {
              await DownloadManager.instance.cancel(taskId);
            }
          });
        },

        onProgress: onProgress,

        onStatus: (status) {
          debugPrint('Native download status: $status');

          switch (status) {
            case TaskStatus.enqueued:
              onStatus?.call('Download queued');
              break;

            case TaskStatus.running:
              onStatus?.call('Downloading map');
              break;

            case TaskStatus.waitingToRetry:
              onStatus?.call('Retrying download');
              break;

            case TaskStatus.paused:
              onStatus?.call('Download paused');
              break;

            case TaskStatus.complete:
              onStatus?.call('Download completed');
              break;

            case TaskStatus.failed:
              onStatus?.call('Download failed');
              break;

            case TaskStatus.canceled:
              onStatus?.call('Download cancelled');
              break;

            default:
              break;
          }
        },
      );

      _checkCancellation(cancelToken);

      if (result.status != TaskStatus.complete) {
        throw StateError(
          'Background download failed: '
          '${result.status} - ${result.exception}',
        );
      }

      if (!await file.exists()) {
        throw StateError('Downloaded file not found');
      }

      debugPrint('Native download completed');
      debugPrint('File size: ${await file.length()}');

      onProgress(1.0);
    } finally {
      active = false;
      _activeTaskId = null;
    }
  }

  // Delete downloaded map.
  Future<void> deleteState(String id) async {
    final file = await mapFile(id);

    if (await file.exists()) {
      await file.delete();
    }
  }

  // Offline glyph URL for MapLibre.
  Future<String> glyphsUrl() async {
    final dir = await root;

    final baseUri = Uri.directory('${dir.path}/glyphs').toString();

    return '$baseUri{fontstack}/{range}.pbf';
  }

  void _checkCancellation(CancelToken? cancelToken) {
    if (cancelToken != null && cancelToken.isCancelled) {
      throw cancelToken.cancelError!;
    }
  }

  Future<void> cancelNativeDownload() async {
    final taskId = _activeTaskId;

    if (taskId != null) {
      await DownloadManager.instance.cancel(taskId);
    }
  }
}
