import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sa7bi_ai/config/app_config.dart';
import 'package:sa7bi_ai/services/sa7bi_network_client.dart';

void main() {
  group('Sa7biNetworkClient lifecycle', () {
    late HttpServer server;
    late Uri baseUri;
    late StreamSubscription<HttpRequest> serverSubscription;

    final requestPaths = <String>[];

    setUp(() async {
      requestPaths.clear();

      server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        0,
      );

      baseUri = Uri(
        scheme: 'http',
        host: '127.0.0.1',
        port: server.port,
      );

      serverSubscription = server.listen((request) async {
        requestPaths.add(request.uri.path);

        if (request.uri.path == '/health-fail') {
          request.response
            ..statusCode = HttpStatus.serviceUnavailable
            ..write('health check failed');
        } else if (request.uri.path == '/slow') {
          await Future<void>.delayed(
            const Duration(milliseconds: 300),
          );

          request.response
            ..statusCode = HttpStatus.ok
            ..write('slow response');
        } else {
          request.response
            ..statusCode = HttpStatus.ok
            ..write('ok');
        }

        try {
          await request.response.close();
        } on HttpException {
          // The test server may already have been closed.
        } on SocketException {
          // The client or server may have disconnected.
        }
      });
    });

    tearDown(() async {
      Sa7biNetworkClient.close();
      await serverSubscription.cancel();
      await server.close(force: true);
    });

    test('uses longer timeouts for weak connections', () {
      expect(
        Sa7biNetworkClient.connectionTimeout,
        const Duration(seconds: 12),
      );
      expect(
        Sa7biNetworkClient.safeRequestTimeout,
        const Duration(seconds: 8),
      );
      expect(
        Sa7biNetworkClient.fallbackRequestTimeout,
        const Duration(seconds: 12),
      );
      expect(Sa7biNetworkClient.maximumAttempts, 2);
      expect(
        Sa7biNetworkClient.retryDelay,
        const Duration(milliseconds: 500),
      );
    });

    test('consecutive requests work in the same Zone', () async {
      await http.runWithClient(
        () async {
          final first = await http
              .get(baseUri.resolve('/first'))
              .timeout(const Duration(seconds: 5));

          final second = await http
              .get(baseUri.resolve('/second'))
              .timeout(const Duration(seconds: 5));

          expect(first.statusCode, HttpStatus.ok);
          expect(second.statusCode, HttpStatus.ok);
          expect(first.body, 'ok');
          expect(second.body, 'ok');
        },
        Sa7biNetworkClient.factory,
      );

      expect(requestPaths, contains('/first'));
      expect(requestPaths, contains('/second'));
    });

    test('Zone client is independent from persistent client', () async {
      final persistent = Sa7biNetworkClient.client;
      final zoneClient = Sa7biNetworkClient.factory();

      expect(identical(zoneClient, persistent), isFalse);

      zoneClient.close();

      final response = await persistent
          .get(baseUri.resolve('/persistent'))
          .timeout(const Duration(seconds: 5));

      expect(response.statusCode, HttpStatus.ok);
      expect(response.body, 'ok');
    });

    test('HTTP 503 does not prevent the next request', () async {
      final client = Sa7biNetworkClient.client;

      final failedHealth = await client
          .get(baseUri.resolve('/health-fail'))
          .timeout(const Duration(seconds: 5));

      expect(
        failedHealth.statusCode,
        HttpStatus.serviceUnavailable,
      );

      final next = await client
          .get(baseUri.resolve('/next'))
          .timeout(const Duration(seconds: 5));

      expect(next.statusCode, HttpStatus.ok);
      expect(next.body, 'ok');
    });

    test('persistent client can be recreated after close', () async {
      final oldClient = Sa7biNetworkClient.client;

      final before = await oldClient
          .get(baseUri.resolve('/before-close'))
          .timeout(const Duration(seconds: 5));

      expect(before.statusCode, HttpStatus.ok);

      Sa7biNetworkClient.close();

      final newClient = Sa7biNetworkClient.client;

      expect(identical(oldClient, newClient), isFalse);

      final after = await newClient
          .get(baseUri.resolve('/after-close'))
          .timeout(const Duration(seconds: 5));

      expect(after.statusCode, HttpStatus.ok);
      expect(after.body, 'ok');
    });

    test('a timed-out request does not stop the next request', () async {
      final client = Sa7biNetworkClient.client;

      await expectLater(
        client
            .get(baseUri.resolve('/slow'))
            .timeout(const Duration(milliseconds: 50)),
        throwsA(isA<TimeoutException>()),
      );

      final next = await client
          .get(baseUri.resolve('/after-timeout'))
          .timeout(const Duration(seconds: 5));

      expect(next.statusCode, HttpStatus.ok);
      expect(next.body, 'ok');
      expect(requestPaths, contains('/slow'));
      expect(requestPaths, contains('/after-timeout'));
    });
  });

  group('Sa7biNetworkClient GET failover', () {
    test('HTTP 503 on primary sends request to fallback Worker', () async {
      var primaryCalls = 0;
      var fallbackCalls = 0;

      Uri? fallbackUri;
      String? fallbackHeader;

      final primary = MockClient((request) async {
        primaryCalls++;

        expect(
          request.url.host,
          AppConfig.backendPrimaryHost,
        );

        return http.Response(
          'primary unavailable',
          HttpStatus.serviceUnavailable,
          request: request,
        );
      });

      final fallback = MockClient((request) async {
        fallbackCalls++;

        fallbackUri = request.url;
        fallbackHeader = request.headers['x-test-header'];

        return http.Response(
          'fallback ok',
          HttpStatus.ok,
          request: request,
        );
      });

      final client =
          Sa7biNetworkClient.createClientForTesting(
        primary: primary,
        fallback: fallback,
      );

      addTearDown(client.close);

      final uri = Uri.parse(
        '${AppConfig.backendBaseUrl}/v1/news?source=test&page=2',
      );

      final response = await client.get(
        uri,
        headers: const {
          'x-test-header': 'preserved-value',
        },
      );

      expect(response.statusCode, HttpStatus.ok);
      expect(response.body, 'fallback ok');

      expect(primaryCalls, 1);
      expect(fallbackCalls, 1);

      expect(
        fallbackUri!.host,
        AppConfig.backendFallbackHost,
      );

      expect(fallbackUri!.scheme, 'https');
      expect(fallbackUri!.path, '/v1/news');
      expect(
        fallbackUri!.queryParameters['source'],
        'test',
      );
      expect(
        fallbackUri!.queryParameters['page'],
        '2',
      );

      expect(fallbackHeader, 'preserved-value');
    });

    test('HTTP 4xx does not trigger fallback', () async {
      var fallbackCalls = 0;

      final primary = MockClient((request) async {
        return http.Response(
          'not found',
          HttpStatus.notFound,
          request: request,
        );
      });

      final fallback = MockClient((request) async {
        fallbackCalls++;

        return http.Response(
          'unexpected fallback',
          HttpStatus.ok,
          request: request,
        );
      });

      final client =
          Sa7biNetworkClient.createClientForTesting(
        primary: primary,
        fallback: fallback,
      );

      addTearDown(client.close);

      final response = await client.get(
        Uri.parse(
          '${AppConfig.backendBaseUrl}/v1/news/missing',
        ),
      );

      expect(response.statusCode, HttpStatus.notFound);
      expect(fallbackCalls, 0);
    });

    test('requests to other hosts never use fallback', () async {
      var fallbackCalls = 0;

      final primary = MockClient((request) async {
        return http.Response(
          'primary response',
          HttpStatus.ok,
          request: request,
        );
      });

      final fallback = MockClient((request) async {
        fallbackCalls++;

        return http.Response(
          'unexpected fallback',
          HttpStatus.ok,
          request: request,
        );
      });

      final client =
          Sa7biNetworkClient.createClientForTesting(
        primary: primary,
        fallback: fallback,
      );

      addTearDown(client.close);

      final response = await client.get(
        Uri.parse('https://example.com/test'),
      );

      expect(response.statusCode, HttpStatus.ok);
      expect(response.body, 'primary response');
      expect(fallbackCalls, 0);
    });
  });

  group('Sa7biNetworkClient POST failover safety', () {
    test('identified AI POST can use fallback after socket failure', () async {
      var primaryCalls = 0;
      var fallbackCalls = 0;

      Uri? fallbackUri;
      String? fallbackRequestId;
      String? fallbackDeviceId;
      String? fallbackBody;

      final primary = MockClient((request) async {
        primaryCalls++;

        throw const SocketException(
          'Simulated primary connection failure',
        );
      });

      final fallback = MockClient((request) async {
        fallbackCalls++;

        fallbackUri = request.url;
        fallbackRequestId =
            request.headers['x-sa7bi-request-id'];
        fallbackDeviceId =
            request.headers['x-sa7bi-device-id'];
        fallbackBody = request.body;

        return http.Response(
          '{"ok":true}',
          HttpStatus.ok,
          request: request,
          headers: const {
            'content-type': 'application/json',
          },
        );
      });

      final client =
          Sa7biNetworkClient.createClientForTesting(
        primary: primary,
        fallback: fallback,
      );

      addTearDown(client.close);

      const requestBody = '{"message":"test request"}';

      final response = await client.post(
        Uri.parse(AppConfig.aiChatEndpoint),
        headers: const {
          'content-type': 'application/json',
          'x-sa7bi-request-id': 'test-request-123',
          'x-sa7bi-device-id': 'test-device-456',
        },
        body: requestBody,
      );

      expect(response.statusCode, HttpStatus.ok);
      expect(primaryCalls, 1);
      expect(fallbackCalls, 1);

      expect(
        fallbackUri!.host,
        AppConfig.backendFallbackHost,
      );

      expect(fallbackUri!.path, '/v1/chat');
      expect(fallbackRequestId, 'test-request-123');
      expect(fallbackDeviceId, 'test-device-456');
      expect(fallbackBody, requestBody);
      expect(
        response.body,
        '{"ok":true}',
      );
    });

    test('unidentified AI POST never uses fallback', () async {
      var primaryCalls = 0;
      var fallbackCalls = 0;

      final primary = MockClient((request) async {
        primaryCalls++;

        throw const SocketException(
          'Simulated primary connection failure',
        );
      });

      final fallback = MockClient((request) async {
        fallbackCalls++;

        return http.Response(
          'unexpected fallback',
          HttpStatus.ok,
          request: request,
        );
      });

      final client =
          Sa7biNetworkClient.createClientForTesting(
        primary: primary,
        fallback: fallback,
      );

      addTearDown(client.close);

      await expectLater(
        client.post(
          Uri.parse(AppConfig.aiChatEndpoint),
          headers: const {
            'content-type': 'application/json',
          },
          body: '{"message":"test"}',
        ),
        throwsA(isA<SocketException>()),
      );

      expect(primaryCalls, 1);
      expect(fallbackCalls, 0);
    });

    test('ordinary POST never uses AI fallback', () async {
      var primaryCalls = 0;
      var fallbackCalls = 0;

      final primary = MockClient((request) async {
        primaryCalls++;

        throw const SocketException(
          'Simulated primary connection failure',
        );
      });

      final fallback = MockClient((request) async {
        fallbackCalls++;

        return http.Response(
          'unexpected fallback',
          HttpStatus.ok,
          request: request,
        );
      });

      final client =
          Sa7biNetworkClient.createClientForTesting(
        primary: primary,
        fallback: fallback,
      );

      addTearDown(client.close);

      await expectLater(
        client.post(
          Uri.parse(
            '${AppConfig.backendBaseUrl}/v1/monetization',
          ),
          body: '{"action":"test"}',
        ),
        throwsA(isA<SocketException>()),
      );

      expect(primaryCalls, 1);
      expect(fallbackCalls, 0);
    });

    test('AI POST timeout is not retried through fallback', () async {
      var primaryCalls = 0;
      var fallbackCalls = 0;

      final primary = MockClient((request) async {
        primaryCalls++;

        throw TimeoutException(
          'Simulated AI request timeout',
        );
      });

      final fallback = MockClient((request) async {
        fallbackCalls++;

        return http.Response(
          'unexpected fallback',
          HttpStatus.ok,
          request: request,
        );
      });

      final client =
          Sa7biNetworkClient.createClientForTesting(
        primary: primary,
        fallback: fallback,
      );

      addTearDown(client.close);

      await expectLater(
        client.post(
          Uri.parse(AppConfig.aiChatEndpoint),
          headers: const {
            'x-sa7bi-request-id': 'timeout-request',
            'x-sa7bi-device-id': 'timeout-device',
          },
          body: jsonEncode({
            'message': 'timeout test',
          }),
        ),
        throwsA(isA<TimeoutException>()),
      );

      expect(primaryCalls, 1);
      expect(fallbackCalls, 0);
    });
  });
}
