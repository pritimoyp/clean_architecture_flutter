import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:logger/logger.dart';
import 'base_cache.dart';

class LocalStorageCache extends BaseCache {
  static const String _lastCachedAtKey = "cache_control:last_cached_at";
  static const String _dataSuffix = ":data";
  static const String _expiresAtSuffix = ":expires_at";

  final FlutterSecureStorage _storage;
  final Logger _logger;

  LocalStorageCache({
    FlutterSecureStorage? storage,
    Logger? logger,
  })  : _storage = storage ?? const FlutterSecureStorage(),
        _logger = logger ?? Logger();

  String _dataKey(String key) => "$key$_dataSuffix";
  String _expiresAtKey(String key) => "$key$_expiresAtSuffix";

  @override
  Future<String?> get(String key) async {
    try {
      if (await isExpired(key)) {
        await remove(key);
        return null;
      }

      final data = await _storage.read(key: _dataKey(key));

      if (data != null) {
        _logger.d("Cache hit for key: $key");
      }

      return data;
    } on PlatformException catch (e) {
      _logger.e("PlatformException getting cache for key $key: ${e.message}");
      return null;
    } catch (e) {
      _logger.e("Error getting cache for key $key: $e");
      return null;
    }
  }

  @override
  Future<void> put(String key, String value, Duration duration) async {
    try {
      final expiresAt = DateTime.now().add(duration).millisecondsSinceEpoch;

      await Future.wait([
        _storage.write(key: _dataKey(key), value: value),
        _storage.write(key: _expiresAtKey(key), value: expiresAt.toString()),
        _setLastCachedAt(),
      ]);

      _logger.d("Cached key: $key with duration: ${duration.inMinutes}m");
    } on PlatformException catch (e) {
      _logger.e("PlatformException putting cache for key $key: ${e.message}");
      rethrow;
    } catch (e) {
      _logger.e("Error putting cache for key $key: $e");
      rethrow;
    }
  }

  @override
  Future<void> forever(String key, String value) async {
    try {
      await Future.wait([
        _storage.write(key: _dataKey(key), value: value),
        _setLastCachedAt(),
      ]);

      _logger.d("Cached key forever: $key");
    } on PlatformException catch (e) {
      _logger.e("PlatformException caching forever for key $key: ${e.message}");
      rethrow;
    } catch (e) {
      _logger.e("Error caching forever for key $key: $e");
      rethrow;
    }
  }

  @override
  Future<bool> has(String key) async {
    try {
      if (await isExpired(key)) {
        await remove(key);
        return false;
      }

      final value = await _storage.read(key: _dataKey(key));
      return value != null;
    } on PlatformException catch (e) {
      _logger.e("PlatformException checking existence for key $key: ${e.message}");
      return false;
    } catch (e) {
      _logger.e("Error checking existence for key $key: $e");
      return false;
    }
  }

  @override
  Future<bool> doesNotHave(String key) async {
    return !(await has(key));
  }

  @override
  Future<bool> isExpired(String key) async {
    try {
      final expiresAt = await _storage.read(key: _expiresAtKey(key));

      // If no expiration is set, the key never expires
      if (expiresAt == null) return false;

      final expirationTime = int.tryParse(expiresAt);
      if (expirationTime == null) {
        _logger.w("Invalid expiration time for key $key: $expiresAt");
        return true; // Treat invalid expiration as expired
      }

      return expirationTime < DateTime.now().millisecondsSinceEpoch;
    } on PlatformException catch (e) {
      _logger.e("PlatformException checking expiration for key $key: ${e.message}");
      return false;
    } catch (e) {
      _logger.e("Error checking expiration for key $key: $e");
      return false;
    }
  }

  @override
  Future<void> remove(String key) async {
    try {
      await Future.wait([
        _storage.delete(key: _dataKey(key)),
        _storage.delete(key: _expiresAtKey(key)),
      ]);

      _logger.d("Removed cache for key: $key");
    } on PlatformException catch (e) {
      _logger.e("PlatformException removing cache for key $key: ${e.message}");
    } catch (e) {
      _logger.e("Error removing cache for key $key: $e");
    }
  }

  @override
  Future<void> removeMultiple(RegExp keyPattern) async {
    try {
      final all = await _storage.readAll();

      // Create patterns for both data and expires_at keys
      final dataPattern = RegExp(keyPattern.pattern + _dataSuffix);
      final expiresPattern = RegExp(keyPattern.pattern + _expiresAtSuffix);

      final deleteFutures = <Future<void>>[];
      int deletedCount = 0;

      for (final key in all.keys) {
        if (dataPattern.hasMatch(key) || expiresPattern.hasMatch(key)) {
          deleteFutures.add(_storage.delete(key: key));
          deletedCount++;
        }
      }

      await Future.wait(deleteFutures);
      _logger.d("Removed $deletedCount keys matching pattern: ${keyPattern.pattern}");
    } on PlatformException catch (e) {
      _logger.e("PlatformException removing multiple keys: ${e.message}");
    } catch (e) {
      _logger.e("Error removing multiple keys: $e");
    }
  }

  @override
  Future<void> flushAll() async {
    try {
      await _storage.deleteAll();
      _logger.i("Flushed all cache");
    } on PlatformException catch (e) {
      _logger.e("PlatformException flushing all cache: ${e.message}");
      rethrow;
    } catch (e) {
      _logger.e("Error flushing all cache: $e");
      rethrow;
    }
  }

  @override
  Future<DateTime?> lastCachedAt() async {
    try {
      final value = await _storage.read(key: _lastCachedAtKey);
      if (value == null) return null;

      return DateTime.tryParse(value);
    } on PlatformException catch (e) {
      _logger.e("PlatformException getting last cached at: ${e.message}");
      return null;
    } catch (e) {
      _logger.e("Error getting last cached at: $e");
      return null;
    }
  }

  Future<void> _setLastCachedAt() async {
    await _storage.write(
      key: _lastCachedAtKey,
      value: DateTime.now().toIso8601String(),
    );
  }

  /// Get all cache keys (excluding metadata keys)
  Future<List<String>> getAllCacheKeys() async {
    try {
      final all = await _storage.readAll();
      return all.keys
          .where((key) => key.endsWith(_dataSuffix))
          .map((key) => key.substring(0, key.length - _dataSuffix.length))
          .toList();
    } catch (e) {
      _logger.e("Error getting all cache keys: $e");
      return [];
    }
  }


  /// Clear all expired cache entries
  Future<int> clearExpired() async {
    try {
      final keys = await getAllCacheKeys();
      int clearedCount = 0;

      for (final key in keys) {
        if (await isExpired(key)) {
          await remove(key);
          clearedCount++;
        }
      }

      _logger.i("Cleared $clearedCount expired cache entries");
      return clearedCount;
    } catch (e) {
      _logger.e("Error clearing expired cache: $e");
      return 0;
    }
  }
}

