import 'package:flutter/foundation.dart';
import 'package:my_sweet_home/features/backup/domain/wipe_all_data_use_case.dart';

sealed class WipeAllDataState {}

final class WipeAllDataInitial extends WipeAllDataState {}

final class WipeAllDataLoading extends WipeAllDataState {}

final class WipeAllDataSuccess extends WipeAllDataState {}

final class WipeAllDataError extends WipeAllDataState {
  final String message;
  WipeAllDataError(this.message);
}

class WipeAllDataController extends ValueNotifier<WipeAllDataState> {
  final WipeAllDataUseCase wipeAllDataUseCase;
  final Future<void> Function()? onWipeCompleted;

  WipeAllDataController({
    required this.wipeAllDataUseCase,
    this.onWipeCompleted,
  }) : super(WipeAllDataInitial());

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> executeWipe() async {
    if (_disposed) return;
    value = WipeAllDataLoading();
    try {
      await wipeAllDataUseCase();
      await onWipeCompleted?.call();
      if (_disposed) return;
      value = WipeAllDataSuccess();
    } catch (_) {
      if (_disposed) return;
      // CA-4.3 / RN-421: Friendly UI message without exposing raw exception
      value = WipeAllDataError(
        'Failed to wipe application data. Please try again.',
      );
    }
  }
}
