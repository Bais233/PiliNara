import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/pages/webdav/webdav.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webdav_client/webdav_client.dart' as dav;

void main() {
  test(
    'Prism isolates backups and only reads legacy on confirmed 404',
    () async {
      const original = '/PiliNara/pilinara_settings_phone.json';
      const prism = '/PiliNara/pilinara_prism_settings_phone.json';
      final stored = {original: 'old'};
      final methods = <String>[];
      var failPut = false;
      int? failGet;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        final path = request.uri.path;
        final response = request.response;
        methods.add('${request.method} $path');
        switch (request.method) {
          case 'OPTIONS':
            response.statusCode = 200;
          case 'MKCOL':
            response.statusCode = 405;
          case 'PUT':
            final data = await utf8.decoder.bind(request).join();
            response.statusCode = failPut ? 503 : 201;
            if (!failPut) stored[path] = data;
          case 'GET':
            response.statusCode =
                failGet ?? (stored.containsKey(path) ? 200 : 404);
            if (response.statusCode == 200) response.write(stored[path]);
          default:
            response.statusCode = 405;
        }
        await response.close();
      });
      final client = dav.newClient('http://127.0.0.1:${server.port}');
      addTearDown(() async {
        client.c.close(force: true);
        await server.close(force: true);
      });
      final files = WebDavSettingsFiles(
        client,
        directory: '/PiliNara',
        platform: 'phone',
        prismAndroid: true,
      );
      expect(await files.restore(() async => false), isNull);
      expect(methods, isNot(contains('GET $original')));
      expect(await files.restore(() async => true), 'old');
      await files.backup('new');
      failPut = true;
      await expectLater(files.backup('failed'), throwsA(isA<DioException>()));
      expect(stored, {original: 'old', prism: 'new'});
      expect(methods.where((m) => m.startsWith('DELETE ')), isEmpty);
      expect(
        await files.restore(() async => throw StateError('unexpected')),
        'new',
      );
      for (final status in [401, 503]) {
        failGet = status;
        await expectLater(
          files.restore(() async => throw StateError('unexpected')),
          throwsA(isA<DioException>()),
        );
      }
    },
  );
}
