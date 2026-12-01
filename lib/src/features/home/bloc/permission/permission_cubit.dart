import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:permission_handler/permission_handler.dart';

enum MediaPermissionStatus { checking, granted, denied }

class PermissionState extends Equatable {
  const PermissionState({
    this.status = MediaPermissionStatus.checking,
  });

  final MediaPermissionStatus status;

  bool get isChecking => status == MediaPermissionStatus.checking;
  bool get isGranted => status == MediaPermissionStatus.granted;

  @override
  List<Object> get props => [status];
}

class PermissionCubit extends Cubit<PermissionState> {
  PermissionCubit({required OnAudioQuery audioQuery})
    : _audioQuery = audioQuery,
      super(const PermissionState());

  final OnAudioQuery _audioQuery;

  Future<void> checkAndRequest({bool retry = false}) async {
    emit(const PermissionState(status: MediaPermissionStatus.checking));
    try {
      final granted = await _audioQuery.checkAndRequest(retryRequest: retry);
      if (granted) {
        if (await Permission.notification.isDenied) {
          await Permission.notification.request();
        }
        emit(const PermissionState(status: MediaPermissionStatus.granted));
      } else {
        emit(const PermissionState(status: MediaPermissionStatus.denied));
      }
    } catch (_) {
      emit(const PermissionState(status: MediaPermissionStatus.denied));
    }
  }
}
