import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

void main() {
  const metadata = GlobeTileSourceMetadata(
    id: 'test-source',
    name: 'Test source',
    attribution: 'Test attribution',
  );
  const request = GlobeTileRequest(
    coordinate: GlobeTileCoordinate(zoom: 0, x: 0, y: 0),
    sourceY: 0,
  );

  group('GlobeResilientRasterTileSource', () {
    test('retries classified transient failures with exponential delay',
        () async {
      var calls = 0;
      final delays = <Duration>[];
      final source = _FakeSource(metadata, (_) async {
        calls++;
        if (calls < 3) {
          throw const GlobeTileSourceException(
            'temporarily unavailable',
            retryable: true,
          );
        }
        return Uint8List.fromList([1, 2, 3]);
      });
      final resilient = GlobeResilientRasterTileSource(
        source: source,
        retryPolicy: const GlobeTileSourceRetryPolicy(
          maxAttempts: 3,
          initialDelay: Duration(milliseconds: 10),
          maximumDelay: Duration(milliseconds: 100),
        ),
        wait: (delay) async => delays.add(delay),
      );

      final result = await resilient.loadTile(request);

      expect(result, [1, 2, 3]);
      expect(calls, 3);
      expect(delays, [
        const Duration(milliseconds: 10),
        const Duration(milliseconds: 20),
      ]);
      expect(resilient.circuitBreaker.state,
          GlobeTileSourceCircuitState.closed);
    });

    test('does not retry permanent failures', () async {
      var calls = 0;
      final source = _FakeSource(metadata, (_) async {
        calls++;
        throw const GlobeTileSourceException(
          'invalid request',
          retryable: false,
          statusCode: 400,
        );
      });
      final resilient = GlobeResilientRasterTileSource(source: source);

      await expectLater(
        resilient.loadTile(request),
        throwsA(isA<GlobeTileSourceException>()),
      );
      expect(calls, 1);
      expect(resilient.circuitBreaker.consecutiveFailures, 0);
    });

    test('normalizes unclassified adapter errors as permanent failures',
        () async {
      final source = _FakeSource(metadata, (_) async {
        throw StateError('adapter rejected an invalid request');
      });
      final resilient = GlobeResilientRasterTileSource(source: source);

      await expectLater(
        resilient.loadTile(request),
        throwsA(
          isA<GlobeTileSourceException>()
              .having((error) => error.retryable, 'retryable', isFalse)
              .having((error) => error.cause, 'cause', isA<StateError>()),
        ),
      );
    });

    test('honors provider retry-after as a minimum delay', () async {
      var calls = 0;
      final delays = <Duration>[];
      final source = _FakeSource(metadata, (_) async {
        calls++;
        if (calls == 1) {
          throw const GlobeTileSourceException(
            'rate limited',
            retryable: true,
            retryAfter: Duration(seconds: 3),
            statusCode: 429,
          );
        }
        return Uint8List.fromList([9]);
      });
      final resilient = GlobeResilientRasterTileSource(
        source: source,
        retryPolicy: const GlobeTileSourceRetryPolicy(
          maxAttempts: 2,
          initialDelay: Duration(milliseconds: 100),
        ),
        wait: (delay) async => delays.add(delay),
      );

      await resilient.loadTile(request);
      expect(delays, [const Duration(seconds: 3)]);
    });

    test('opens after threshold and admits one half-open recovery probe',
        () async {
      var now = DateTime.utc(2026, 1, 1);
      var calls = 0;
      final source = _FakeSource(metadata, (_) async {
        calls++;
        if (calls == 1) {
          throw const GlobeTileSourceException(
            'upstream unavailable',
            retryable: true,
          );
        }
        return Uint8List.fromList([7]);
      });
      final breaker = GlobeTileSourceCircuitBreaker(
        failureThreshold: 1,
        openDuration: const Duration(seconds: 5),
        clock: () => now,
      );
      final resilient = GlobeResilientRasterTileSource(
        source: source,
        circuitBreaker: breaker,
        retryPolicy: const GlobeTileSourceRetryPolicy(maxAttempts: 1),
      );

      await expectLater(
        resilient.loadTile(request),
        throwsA(isA<GlobeTileSourceException>()),
      );
      expect(breaker.state, GlobeTileSourceCircuitState.open);
      await expectLater(
        resilient.loadTile(request),
        throwsA(isA<GlobeTileSourceCircuitOpenException>()),
      );
      expect(calls, 1);

      now = now.add(const Duration(seconds: 6));
      expect(breaker.state, GlobeTileSourceCircuitState.halfOpen);
      await resilient.loadTile(request);
      expect(calls, 2);
      expect(breaker.state, GlobeTileSourceCircuitState.closed);
      expect(breaker.consecutiveFailures, 0);
    });

    test('does not let a late success close an open circuit', () {
      var now = DateTime.utc(2026, 1, 1);
      final breaker = GlobeTileSourceCircuitBreaker(
        failureThreshold: 1,
        openDuration: const Duration(seconds: 5),
        clock: () => now,
      );

      // A request began while closed, then another request opened the circuit.
      final lateRequest = breaker.beforeRequest('test-source');
      final failingRequest = breaker.beforeRequest('test-source');
      breaker.recordRetryableFailure(failingRequest);
      breaker.recordSuccess(lateRequest);

      expect(breaker.state, GlobeTileSourceCircuitState.open);
      now = now.add(const Duration(seconds: 6));
      final recoveryProbe = breaker.beforeRequest('test-source');
      breaker.recordSuccess(recoveryProbe);
      expect(breaker.state, GlobeTileSourceCircuitState.closed);
    });

    test('allows only one half-open recovery probe', () {
      var now = DateTime.utc(2026, 1, 1);
      final breaker = GlobeTileSourceCircuitBreaker(
        failureThreshold: 1,
        openDuration: const Duration(seconds: 1),
        clock: () => now,
      );
      final initialRequest = breaker.beforeRequest('test-source');
      breaker.recordRetryableFailure(initialRequest);
      now = now.add(const Duration(seconds: 2));

      final recoveryProbe = breaker.beforeRequest('test-source');
      expect(
        () => breaker.beforeRequest('test-source'),
        throwsA(isA<GlobeTileSourceCircuitOpenException>()),
      );
      breaker.recordSuccess(recoveryProbe);
      expect(breaker.state, GlobeTileSourceCircuitState.closed);
    });

    test('reopens when a half-open probe fails permanently', () async {
      var now = DateTime.utc(2026, 1, 1);
      var retryableFailure = true;
      final source = _FakeSource(metadata, (_) async {
        throw GlobeTileSourceException(
          'still unavailable',
          retryable: retryableFailure,
        );
      });
      final breaker = GlobeTileSourceCircuitBreaker(
        failureThreshold: 1,
        openDuration: const Duration(seconds: 2),
        clock: () => now,
      );
      final resilient = GlobeResilientRasterTileSource(
        source: source,
        circuitBreaker: breaker,
        retryPolicy: const GlobeTileSourceRetryPolicy(maxAttempts: 1),
      );

      await expectLater(
        resilient.loadTile(request),
        throwsA(isA<GlobeTileSourceException>()),
      );
      expect(breaker.state, GlobeTileSourceCircuitState.open);
      now = now.add(const Duration(seconds: 3));
      retryableFailure = false;
      await expectLater(
        resilient.loadTile(request),
        throwsA(isA<GlobeTileSourceException>()),
      );
      expect(breaker.state, GlobeTileSourceCircuitState.open);
    });
  });
}

class _FakeSource implements GlobeRasterTileSource {
  _FakeSource(this.metadata, this.onLoad);

  @override
  final GlobeTileSourceMetadata metadata;

  final Future<Uint8List?> Function(GlobeTileRequest request) onLoad;

  @override
  Future<Uint8List?> loadTile(GlobeTileRequest request) => onLoad(request);
}
