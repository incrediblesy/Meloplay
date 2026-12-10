import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:permission_handler/permission_handler.dart';

enum MediaPermissionStatus { checking, granted, denied }

class PermissionState extends Equatable {
  const PermissionState({this.status = MediaPermissionStatus.checking});

  final MediaPermissionStatus status;

  bool get isChecking => status == MediaPermissionStatus.checking;
  bool get isGranted => status == MediaPermissionStatus.granted;

  @override
  List<Object> get props => [status];
}

class PermissionCubit extends Cubit<PermissionState> {
  PermissionCubit({
    required MediaLibrary audioQuery,
    Future<void> Function()? ensureNotificationPermission,
  }) : _audioQuery = audioQuery,
       _ensureNotificationPermission =
           ensureNotificationPermission ?? _defaultEnsureNotificationPermission,
       super(const PermissionState());

  final MediaLibrary _audioQuery;
  final Future<void> Function() _ensureNotificationPermission;

  static Future<void> _defaultEnsureNotificationPermission() async {
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }
  }

  Future<void> checkAndRequest({bool retry = false}) async {
    emit(const PermissionState(status: MediaPermissionStatus.checking));
    try {
      final granted = await _audioQuery.checkAndRequest(retryRequest: retry);
      if (granted) {
        await _ensureNotificationPermission();
        emit(const PermissionState(status: MediaPermissionStatus.granted));
      } else {
        emit(const PermissionState(status: MediaPermissionStatus.denied));
      }
    } catch (_) {
      emit(const PermissionState(status: MediaPermissionStatus.denied));
    }
  }
}
