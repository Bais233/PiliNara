import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/utils/dlna_utils.dart';
import 'package:dlna_dart/dlna.dart';
import 'package:dlna_dart/xmlParser.dart';
import 'package:flutter_test/flutter_test.dart';

DLNADevice deviceWithControlUrl(String path) => DLNADevice(
  DeviceInfo(
    'http://192.0.2.1:49152',
    'urn:schemas-upnp-org:device:MediaRenderer:1',
    'Test TV',
    [
      {
        'serviceType': 'urn:schemas-upnp-org:service:AVTransport:1',
        'serviceId': 'urn:upnp-org:serviceId:AVTransport',
        'controlURL': path,
      },
    ],
  ),
);

void main() {
  test('legacy Lebo control URL resolves before sending a cast request', () {
    final device = deviceWithControlUrl(
      '_urn:schemas-upnp-org:service:AVTransport_control',
    );
    // dlna_dart 0.1.4 handles the bare legacy path itself. Its HTTP client
    // uses Uri.parse to normalize the optional './' compatibility prefix.
    expect(
      Uri.parse(device.controlURL('AVTransport')).toString(),
      'http://192.0.2.1:49152/_urn:schemas-upnp-org:service:AVTransport_control',
    );

    normalizeLegacyDlnaControlUrls(device);

    expect(
      Uri.parse(device.controlURL('AVTransport')).toString(),
      'http://192.0.2.1:49152/_urn:schemas-upnp-org:service:AVTransport_control',
    );
    normalizeLegacyDlnaControlUrls(device);
    expect(
      device.info.serviceList.single['controlURL'],
      './_urn:schemas-upnp-org:service:AVTransport_control',
    );
  });

  test('standard control URLs retain their original resolution', () {
    for (final path in [
      '/upnp/control/AVTransport',
      'upnp/control/AVTransport',
      'http://192.0.2.2:1234/control',
      'https://example.com/control',
    ]) {
      final device = deviceWithControlUrl(path);
      final original = device.controlURL('AVTransport');
      normalizeLegacyDlnaControlUrls(device);
      expect(device.info.serviceList.single['controlURL'], path);
      expect(device.controlURL('AVTransport'), original);
    }
  });

  test('all legacy services use the port advertised by the receiver', () {
    final device = DLNADevice(
      DeviceInfo(
        'http://192.0.2.1:54321',
        'urn:schemas-upnp-org:device:MediaRenderer:1',
        'Test TV',
        [
          for (final service in ['AVTransport', 'RenderingControl'])
            {
              'serviceType': 'urn:schemas-upnp-org:service:$service:1',
              'serviceId': 'urn:upnp-org:serviceId:$service',
              'controlURL': '_urn:schemas-upnp-org:service:${service}_control',
            },
        ],
      ),
    );
    normalizeLegacyDlnaControlUrls(device);
    for (final service in ['AVTransport', 'RenderingControl']) {
      expect(
        Uri.parse(device.controlURL(service)).toString(),
        'http://192.0.2.1:54321/_urn:schemas-upnp-org:service:${service}_control',
      );
    }
  });

  test(
    'cast commands reach the advertised local receiver and service',
    () async {
      final receiver = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => receiver.close(force: true));
      final requests = <(String, String, String?, String)>[];
      receiver.listen((request) async {
        final body = await utf8.decoder.bind(request).join();
        requests.add((
          request.method,
          request.uri.path,
          request.headers.value('SOAPAction'),
          body,
        ));
        request.response.write('<ok/>');
        await request.response.close();
      });
      final device = DLNADevice(
        DeviceInfo(
          'http://127.0.0.1:${receiver.port}',
          'urn:schemas-upnp-org:device:MediaRenderer:1',
          'Loopback TV',
          [
            for (final name in ['AVTransport', 'RenderingControl'])
              {
                'serviceType': 'urn:schemas-upnp-org:service:$name:1',
                'serviceId': 'urn:upnp-org:serviceId:$name',
                'controlURL': '_urn:schemas-upnp-org:service:${name}_control',
              },
          ],
        ),
      );
      addTearDown(device.dispose);
      normalizeLegacyDlnaControlUrls(device);
      // As on the cast page, the URL is just SOAP data. No media is fetched.
      await device.setUrl(
        'https://example.invalid/video.mp4?a=1&b=2',
        title: '测试',
      );
      await device.play();
      await device.volume(24);

      expect(requests, hasLength(3));
      const transport = '/_urn:schemas-upnp-org:service:AVTransport_control';
      const rendering =
          '/_urn:schemas-upnp-org:service:RenderingControl_control';
      expect(requests.map((r) => r.$1), everyElement('POST'));
      expect(requests.map((r) => r.$2), [transport, transport, rendering]);
      expect(requests[0].$3, contains('AVTransport:1#SetAVTransportURI'));
      expect(requests[0].$4, contains('video.mp4?a=1&amp;b=2'));
      expect(requests[1].$3, contains('AVTransport:1#Play'));
      expect(requests[2].$3, contains('RenderingControl:1#SetVolume'));
      expect(requests[2].$4, contains('>24<'));
    },
  );

  test('DIDL metadata stays escaped inside the SOAP text argument', () {
    final soap = XmlText.setPlayURLXml(
      'https://example.com/video.mp4?a=1&b=2',
      title: 'Test & TV',
      type: VideoMime.mp4,
    );
    expect(soap, contains('<CurrentURIMetaData>&lt;DIDL-Lite'));
    expect(soap, isNot(contains('<CurrentURIMetaData><DIDL-Lite')));
    expect(soap, contains('Test &amp;amp; TV'));
  });
}
