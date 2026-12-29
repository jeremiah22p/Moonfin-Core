import 'package:media_kit/media_kit.dart';
import 'package:server_core/server_core.dart';

import '../../util/platform_detection.dart';

/// Trailers saved beside a title on the server, opened as the files they are.
///
/// The usual way in asks the server how to play each one, and the card preview
/// has it re-encoded, which takes seconds a short trailer doesn't have. mpv
/// plays the file itself, so a TV skips both.
abstract final class SavedTrailers {
  static final _urls = <String, String>{};
  static final _missing = <String, DateTime>{};
  static final _loading = <String, Future<String?>>{};

  /// How long a title without one isn't asked about again.
  static const _missingFor = Duration(minutes: 5);

  static bool get supported =>
      PlatformDetection.isTV &&
      !PlatformDetection.isWeb &&
      !PlatformDetection.useApplePreviewPlayer;

  /// The address of the first trailer saved with [itemId], or null when there
  /// is none or it can't be opened this way. Never throws.
  static Future<String?> urlFor(MediaServerClient client, String itemId) {
    if (!supported ||
        (client.serverType != ServerType.jellyfin &&
            client.serverType != ServerType.emby)) {
      return Future.value();
    }
    final key = '${client.baseUrl}|$itemId';
    final known = _urls[key];
    if (known != null) return Future.value(known);
    final missedAt = _missing[key];
    if (missedAt != null &&
        DateTime.now().difference(missedAt) < _missingFor) {
      return Future.value();
    }
    return _loading[key] ??= _load(client, itemId, key).whenComplete(() {
      _loading.remove(key);
    });
  }

  static Future<String?> _load(
    MediaServerClient client,
    String itemId,
    String key,
  ) async {
    try {
      final trailers = await client.itemsApi.getLocalTrailers(itemId);
      for (final trailer in trailers) {
        final url = fileUrl(
          trailer,
          baseUrl: client.baseUrl,
          tokenParam: client.serverType.tokenQueryParam,
          token: client.accessToken,
        );
        if (url != null) return _urls[key] = url;
      }
      _missing[key] = DateTime.now();
    } catch (_) {}
    return null;
  }

  /// The address of [trailer]'s own file.
  static String? fileUrl(
    Map<String, dynamic> trailer, {
    required String baseUrl,
    required String tokenParam,
    String? token,
  }) {
    final id = trailer['Id']?.toString() ?? '';
    final base = Uri.tryParse(baseUrl.trim());
    if (id.isEmpty || base == null || !base.hasScheme || base.host.isEmpty) {
      return null;
    }
    final source = (trailer['MediaSources'] as List?)
        ?.whereType<Map>()
        .firstOrNull;
    final path = trailer['Path']?.toString() ?? '';
    final dot = path.lastIndexOf('.');
    final container =
        (source?['Container'] ?? trailer['Container'])
            ?.toString()
            .split(',')
            .first ??
        (dot < 0 ? '' : path.substring(dot + 1));
    final root = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;
    final sourceId = source?['Id']?.toString();
    return base
        .replace(
          path:
              '$root/Videos/$id/stream${container.isEmpty ? '' : '.$container'}',
          queryParameters: {
            'Static': 'true',
            'MediaSourceId': ?sourceId,
            tokenParam: ?token,
          },
        )
        .toString();
  }

  /// Sets [player] up to show the first picture sooner: less of the file read
  /// before it starts, and no waiting for the cache to fill.
  static Future<void> readyPlayer(Player player) async {
    final platform = player.platform;
    if (platform is! NativePlayer) return;
    try {
      final dynamic native = platform;
      await native.setProperty('demuxer-lavf-probesize', '1000000');
      await native.setProperty('demuxer-lavf-analyzeduration', '0.5');
      await native.setProperty('cache-pause-initial', 'no');
    } catch (_) {}
  }
}
