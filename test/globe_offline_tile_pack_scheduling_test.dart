import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

void main() {
  group('GlobeOfflineTilePackInMemoryRequestCoordinator', () {
    test('enforces one shared concurrency limit per source', () async {
      final coordinator = GlobeOfflineTilePackInMemoryRequestCoordinator();
      final firstStarted = Completer<void>();
      final releaseFirst = Completer<void>();
      var secondStarted = false;

      final first = coordinator.schedule<void>(
        sourceId: 'tiles',
        policy: (_) => const GlobeOfflineTilePackRequestPolicy(
          maxConcurrentRequests: 1,
        ),
        request: () async {
          firstStarted.complete();
          await releaseFirst.future;
        },
      );
      final second = coordinator.schedule<void>(
        sourceId: 'tiles',
        policy: (_) => const GlobeOfflineTilePackRequestPolicy(
          maxConcurrentRequests: 1,
        ),
        request: () async {
          secondStarted = true;
        },
      );

      await firstStarted.future;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(secondStarted, isFalse);

      releaseFirst.complete();
      await Future.wait([first, second]);
      expect(secondStarted, isTrue);
    });

    test('keeps independent sources independent', () async {
      final coordinator = GlobeOfflineTilePackInMemoryRequestCoordinator();
      final blocked = Completer<void>();
      final started = Completer<void>();

      final first = coordinator.schedule<void>(
        sourceId: 'source-a',
        policy: (_) => const GlobeOfflineTilePackRequestPolicy(
          maxConcurrentRequests: 1,
        ),
        request: () => blocked.future,
      );
      final second = coordinator.schedule<void>(
        sourceId: 'source-b',
        policy: (_) => const GlobeOfflineTilePackRequestPolicy(
          maxConcurrentRequests: 1,
        ),
        request: () async => started.complete(),
      );

      await started.future;
      blocked.complete();
      await Future.wait([first, second]);
    });

    test('spaces request starts according to the live policy', () async {
      final coordinator = GlobeOfflineTilePackInMemoryRequestCoordinator();
      final starts = <DateTime>[];
      final policy = (_) => const GlobeOfflineTilePackRequestPolicy(
            maxConcurrentRequests: 2,
            minimumRequestInterval: Duration(milliseconds: 20),
          );

      await Future.wait(List.generate(3, (_) {
        return coordinator.schedule<void>(
          sourceId: 'rate-limited',
          policy: policy,
          request: () async {
            starts.add(DateTime.now());
          },
        );
      }));

      expect(starts, hasLength(3));
      for (var index = 1; index < starts.length; index++) {
        expect(
          starts[index].difference(starts[index - 1]),
          greaterThanOrEqualTo(const Duration(milliseconds: 15)),
        );
      }
    });

    test('re-reads a dynamic concurrency policy for queued work', () async {
      final coordinator = GlobeOfflineTilePackInMemoryRequestCoordinator();
      final release = Completer<void>();
      final started = <int>[];
      var limit = 1;

      final requests = List.generate(3, (index) {
        return coordinator.schedule<void>(
          sourceId: 'adaptive',
          policy: (_) => GlobeOfflineTilePackRequestPolicy(
            maxConcurrentRequests: limit,
          ),
          request: () async {
            started.add(index);
            if (index == 0) await release.future;
          },
        );
      });

      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(started, [0]);
      limit = 2;
      release.complete();
      await Future.wait(requests);
      expect(started, [0, 1, 2]);
    });
  });

  group('GlobeOfflineTilePackRetryBackoff', () {
    test('computes bounded exponential delays', () {
      const policy = GlobeOfflineTilePackRetryBackoff(
        initialDelay: Duration(milliseconds: 100),
        multiplier: 2,
        maximumDelay: Duration(milliseconds: 350),
      );

      expect(policy.delayBeforeRetry(1), const Duration(milliseconds: 100));
      expect(policy.delayBeforeRetry(2), const Duration(milliseconds: 200));
      expect(policy.delayBeforeRetry(3), const Duration(milliseconds: 350));
      expect(policy.delayBeforeRetry(4), const Duration(milliseconds: 350));
    });

    test('preserves immediate retry behavior by default', () {
      const policy = GlobeOfflineTilePackRetryBackoff();
      expect(policy.delayBeforeRetry(1), Duration.zero);
    });
  });
}
