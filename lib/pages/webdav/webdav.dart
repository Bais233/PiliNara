import 'dart:convert';
import 'dart:io' show Platform;

import 'package:dio/dio.dart' show DioException;

import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:webdav_client/webdav_client.dart' as webdav;

typedef _WebDavConfig = ({
  String uri,
  String username,
  String password,
  String directory,
});

class WebDav {
  _WebDavConfig? _clientConfig;
  webdav.Client? _client;

  WebDav._internal();
  static final WebDav _instance = WebDav._internal();
  factory WebDav() => _instance;

  _WebDavConfig _getConfig() {
    String directory = Pref.webdavDirectory;
    if (!directory.endsWith('/')) {
      directory += '/';
    }
    return (
      uri: Pref.webdavUri,
      username: Pref.webdavUsername,
      password: Pref.webdavPassword,
      directory: '$directory${Constants.appName}',
    );
  }

  Future<webdav.Client> _connect(
    _WebDavConfig config, {
    bool force = false,
  }) async {
    final cachedClient = _client;
    if (!force && cachedClient != null && _clientConfig == config) {
      return cachedClient;
    }

    final client =
        webdav.newClient(
            config.uri,
            user: config.username,
            password: config.password,
          )
          ..setHeaders({'accept-charset': 'utf-8'})
          ..setConnectTimeout(12000)
          ..setReceiveTimeout(12000)
          ..setSendTimeout(12000);

    await client.mkdirAll(config.directory);
    _clientConfig = config;
    _client = client;
    return client;
  }

  Future<Pair<bool, String?>> init() async {
    try {
      await _connect(_getConfig(), force: true);

      return Pair(first: true, second: null);
    } catch (e) {
      return Pair(first: false, second: e.toString());
    }
  }

  Future<void> backup() async {
    // Keep the payload bound to the same settings snapshot as the connection.
    final config = _getConfig();
    final data = GStorage.exportAllSettings();
    final webdav.Client client;
    try {
      client = await _connect(config);
    } catch (e) {
      SmartDialog.showToast('备份失败，请检查配置: $e');
      return;
    }
    try {
      await _files(config, client).backup(data);
      SmartDialog.showToast('备份成功');
    } catch (e) {
      SmartDialog.showToast('备份失败: $e');
    }
  }

  Future<void> restore({required Future<bool> Function() confirmLegacy}) async {
    final config = _getConfig();
    final webdav.Client client;
    try {
      client = await _connect(config);
    } catch (e) {
      SmartDialog.showToast('恢复失败，请检查配置: $e');
      return;
    }
    try {
      final data = await _files(config, client).restore(confirmLegacy);
      if (data == null) return;
      await GStorage.importAllSettings(data);
      SmartDialog.showToast('恢复成功');
    } catch (e) {
      SmartDialog.showToast('恢复失败: $e');
    }
  }

  WebDavSettingsFiles _files(_WebDavConfig config, webdav.Client client) =>
      WebDavSettingsFiles(
        client,
        directory: config.directory,
        platform: DeviceUtils.platformName,
        prismAndroid: Platform.isAndroid,
      );
}

class WebDavSettingsFiles {
  const WebDavSettingsFiles(
    this.client, {
    required this.directory,
    required this.platform,
    required this.prismAndroid,
  });

  final webdav.Client client;
  final String directory;
  final String platform;
  final bool prismAndroid;

  String _path(String prefix) => '$directory/${prefix}_settings_$platform.json';

  Future<void> backup(String data) => client.write(
    _path(prismAndroid ? 'pilinara_prism' : 'pilinara'),
    utf8.encode(data),
  );

  Future<String?> restore(Future<bool> Function() confirmLegacy) async {
    if (prismAndroid) {
      try {
        return utf8.decode(await client.read(_path('pilinara_prism')));
      } on DioException catch (error) {
        if (error.response?.statusCode != 404) rethrow;
        if (!await confirmLegacy()) return null;
      }
    }
    try {
      return utf8.decode(await client.read(_path('pilinara')));
    } on DioException catch (error) {
      if (error.response?.statusCode != 404) rethrow;
      return utf8.decode(await client.read(_path('piliplus')));
    }
  }
}
