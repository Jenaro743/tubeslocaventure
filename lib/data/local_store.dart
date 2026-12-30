import 'package:flutter/services.dart';

class LocalStore {
  static const _channel = MethodChannel('com.locaventure.cianjur/local');

  Future<List<String>> readIds(String key) async {
    try {
      return List<String>.from(
        await _channel.invokeMethod<List<dynamic>>('read', {'key': key}) ??
            const [],
      );
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<void> writeIds(String key, List<String> ids) async {
    try {
      await _channel.invokeMethod<void>('write', {'key': key, 'value': ids});
    } on MissingPluginException {
      // Widget tests and unsupported platforms remain usable without native storage.
    } on PlatformException {
      // Keep the current in-memory state if the platform store is unavailable.
    }
  }

  Future<String?> readString(String key) async {
    try {
      return await _channel.invokeMethod<String>('readString', {'key': key});
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> writeString(String key, String value) async {
    try {
      await _channel.invokeMethod<void>('writeString', {
        'key': key,
        'value': value,
      });
    } on PlatformException {
      // Storage is optional outside Android.
    } on MissingPluginException {
      // Storage is optional in widget tests.
    }
  }
}
