import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/library/bloc/permission/permission_cubit.dart';

class _FakeMediaLibrary implements MediaLibrary {
  bool granted = false;
  bool shouldThrow = false;
  bool? lastRetryRequest;

  @override
  Future<bool> checkAndRequest({bool retryRequest = false}) async {
    lastRetryRequest = retryRequest;
    if (shouldThrow) throw Exception('permission error');
    return granted;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('PermissionCubit', () {
    test('emits checking then granted when permission is granted', () async {
      final media = _FakeMediaLibrary()..granted = true;
      var notificationChecked = false;
      final cubit = PermissionCubit(
        audioQuery: media,
        ensureNotificationPermission: () async {
          notificationChecked = true;
        },
      );

      final states = <PermissionStatus>[];
      final sub = cubit.stream.listen(
        (s) => states.add(
          s.isChecking
              ? PermissionStatus.checking
              : (s.isGranted
                    ? PermissionStatus.granted
                    : PermissionStatus.denied),
        ),
      );

      await cubit.checkAndRequest(retry: true);
      await Future<void>.delayed(Duration.zero);

      expect(media.lastRetryRequest, isTrue);
      expect(notificationChecked, isTrue);
      expect(states, [PermissionStatus.checking, PermissionStatus.granted]);

      await sub.cancel();
      await cubit.close();
    });

    test('emits denied when permission is denied or throws', () async {
      final media = _FakeMediaLibrary()..granted = false;
      final cubit = PermissionCubit(
        audioQuery: media,
        ensureNotificationPermission: () async {},
      );

      await cubit.checkAndRequest();
      expect(cubit.state.status, MediaPermissionStatus.denied);

      media.shouldThrow = true;
      await cubit.checkAndRequest();
      expect(cubit.state.status, MediaPermissionStatus.denied);

      await cubit.close();
    });
  });
}

enum PermissionStatus { checking, granted, denied }
