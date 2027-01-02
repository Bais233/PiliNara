import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/config_archive.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  test('Malformed cache keeps all three boxes unchanged on disk', () async {
    final folder = await Directory.systemTemp.createTemp('prism_restore_');
    addTearDown(() async {
      await Hive.close();
      await folder.delete(recursive: true);
    });
    Hive.init(folder.path);
    GStorage.setting = await Hive.openBox('setting');
    GStorage.video = await Hive.openBox('video');
    GStorage.localCache = await Hive.openBox('localcache');
    await GStorage.setting.put('androidPrism', false);
    await GStorage.video.put('volume', 0.8);
    await GStorage.localCache.put('historyPause', true);
    final original = GStorage.exportAllSettings();
    await expectLater(GStorage.importAllSettings('{}'), throwsFormatException);
    final legacy = jsonDecode(original) as Map<String, dynamic>;
    legacy.remove('localcache');
    await GStorage.importAllJsonSettings(legacy);
    for (final invalid in [
      [],
      {'historyPause': 0},
      {
        'blackMids': [1, 'bad'],
      },
    ]) {
      await expectLater(
        GStorage.importAllJsonSettings({
          'setting': {'androidPrism': true},
          'video': {'volume': 0.2},
          'localcache': invalid,
        }),
        throwsFormatException,
      );
    }
    final invalidArchive = Archive()
      ..add(
        ArchiveFile.string(
          ConfigArchive.metaFileName,
          jsonEncode({
            'type': 'data_archive',
            'formatVersion': 65536,
            'appName': 'PiliNara',
          }),
        ),
      )
      ..add(
        ArchiveFile.string(
          ConfigArchive.settingFileName,
          jsonEncode({
            'setting': {'androidPrism': true},
            'video': {'volume': 0.3},
            'localcache': [],
          }),
        ),
      );
    final error = await ConfigArchive.import(
      ZipEncoder().encodeBytes(invalidArchive),
      onWarning: (_) async => true,
    );
    expect(error, contains(ConfigArchive.settingFileName));
    await Future<void>.delayed(Duration.zero);
    await Hive.close();
    expect((await Hive.openBox('setting')).toMap(), {'androidPrism': false});
    expect((await Hive.openBox('video')).toMap(), {'volume': 0.8});
    expect((await Hive.openBox('localcache')).toMap(), {'historyPause': true});
  });
}
