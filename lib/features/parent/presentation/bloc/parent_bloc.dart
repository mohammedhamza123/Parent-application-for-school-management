import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/session_storage.dart';
import '../../data/parent_repository.dart';
import '../../domain/models/parent_models.dart';

sealed class ParentEvent extends Equatable {
  const ParentEvent();

  @override
  List<Object?> get props => [];
}

class ParentLoginRequested extends ParentEvent {
  const ParentLoginRequested(this.username, this.password);

  final String username;
  final String password;

  @override
  List<Object?> get props => [username, password];
}

class ParentSessionRestoreRequested extends ParentEvent {
  const ParentSessionRestoreRequested();
}

class ParentOverviewRequested extends ParentEvent {
  const ParentOverviewRequested();
}

class ParentDailyLimitSaved extends ParentEvent {
  const ParentDailyLimitSaved(this.dailySpendingLimit);

  final double? dailySpendingLimit;

  @override
  List<Object?> get props => [dailySpendingLimit];
}

class ParentLogoutRequested extends ParentEvent {
  const ParentLogoutRequested();
}

class ParentPasswordChangeRequested extends ParentEvent {
  const ParentPasswordChangeRequested({
    required this.currentPassword,
    required this.newPassword,
  });

  final String currentPassword;
  final String newPassword;

  @override
  List<Object?> get props => [currentPassword, newPassword];
}

class ParentDeviceTokenSyncRequested extends ParentEvent {
  const ParentDeviceTokenSyncRequested(this.deviceToken);

  final String deviceToken;

  @override
  List<Object?> get props => [deviceToken];
}

class ParentState extends Equatable {
  const ParentState({
    this.loading = false,
    this.token,
    this.overview,
    this.message,
    this.error,
  });

  final bool loading;
  final String? token;
  final ParentOverview? overview;
  final String? message;
  final String? error;

  ParentState copyWith({
    bool? loading,
    String? token,
    ParentOverview? overview,
    bool clearOverview = false,
    String? message,
    String? error,
  }) {
    return ParentState(
      loading: loading ?? this.loading,
      token: token ?? this.token,
      overview: clearOverview ? null : overview ?? this.overview,
      message: message,
      error: error,
    );
  }

  @override
  List<Object?> get props => [loading, token, overview, message, error];
}

class ParentBloc extends Bloc<ParentEvent, ParentState> {
  ParentBloc(this.repository, this.sessionStorage) : super(const ParentState()) {
    on<ParentLoginRequested>(_onLogin);
    on<ParentSessionRestoreRequested>(_onSessionRestoreRequested);
    on<ParentOverviewRequested>(_onLoadOverview);
    on<ParentDailyLimitSaved>(_onDailyLimitSaved);
    on<ParentLogoutRequested>(_onLogout);
    on<ParentPasswordChangeRequested>(_onPasswordChangeRequested);
    on<ParentDeviceTokenSyncRequested>(_onDeviceTokenSyncRequested);
  }

  final ParentRepository repository;
  final SessionStorage sessionStorage;

  String _messageFromError(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  Future<void> _onSessionRestoreRequested(
    ParentSessionRestoreRequested event,
    Emitter<ParentState> emit,
  ) async {
    emit(state.copyWith(loading: true, error: null, message: null));
    final savedToken = await sessionStorage.readToken();
    if (savedToken == null || savedToken.trim().isEmpty) {
      emit(state.copyWith(loading: false, error: null, message: null));
      return;
    }

    try {
      final overview = await repository.loadOverview(token: savedToken);
      emit(
        state.copyWith(
          loading: false,
          token: savedToken,
          overview: overview,
          error: null,
          message: null,
        ),
      );
    } catch (_) {
      await sessionStorage.clearToken();
      emit(const ParentState());
    }
  }

  Future<void> _onLogin(
    ParentLoginRequested event,
    Emitter<ParentState> emit,
  ) async {
    emit(state.copyWith(loading: true, error: null, message: null));
    try {
      final token = await repository.login(
        username: event.username,
        password: event.password,
      );
      await sessionStorage.saveToken(token);
      final overview = await repository.loadOverview(token: token);
      emit(
        state.copyWith(
          loading: false,
          token: token,
          overview: overview,
          error: null,
          message: 'تم تسجيل الدخول بنجاح',
        ),
      );
    } catch (e) {
      emit(state.copyWith(loading: false, error: _messageFromError(e)));
    }
  }

  Future<void> _onLoadOverview(
    ParentOverviewRequested event,
    Emitter<ParentState> emit,
  ) async {
    if (state.token == null) return;
    emit(state.copyWith(loading: true, error: null, message: null));
    try {
      final overview = await repository.loadOverview(token: state.token!);
      emit(
        state.copyWith(
          loading: false,
          overview: overview,
          error: null,
          message: 'تم تحديث بيانات الطالب',
        ),
      );
    } catch (e) {
      emit(state.copyWith(loading: false, error: _messageFromError(e)));
    }
  }

  Future<void> _onDailyLimitSaved(
    ParentDailyLimitSaved event,
    Emitter<ParentState> emit,
  ) async {
    if (state.token == null) return;
    emit(state.copyWith(loading: true, error: null, message: null));
    try {
      await repository.updateDailyLimit(
        token: state.token!,
        dailySpendingLimit: event.dailySpendingLimit,
      );
      final overview = await repository.loadOverview(token: state.token!);
      emit(
        state.copyWith(
          loading: false,
          overview: overview,
          error: null,
          message:
              event.dailySpendingLimit == null || event.dailySpendingLimit == 0
              ? 'تم إلغاء السقف اليومي'
              : 'تم تحديث السقف اليومي بنجاح',
        ),
      );
    } catch (e) {
      emit(state.copyWith(loading: false, error: _messageFromError(e)));
    }
  }

  Future<void> _onLogout(
    ParentLogoutRequested event,
    Emitter<ParentState> emit,
  ) async {
    await sessionStorage.clearToken();
    emit(const ParentState(message: 'تم تسجيل الخروج'));
  }

  Future<void> _onPasswordChangeRequested(
    ParentPasswordChangeRequested event,
    Emitter<ParentState> emit,
  ) async {
    if (state.token == null) return;
    emit(state.copyWith(loading: true, error: null, message: null));
    try {
      await repository.changePassword(
        token: state.token!,
        currentPassword: event.currentPassword,
        newPassword: event.newPassword,
      );
      emit(
        state.copyWith(
          loading: false,
          error: null,
          message: 'تم تغيير كلمة المرور بنجاح',
        ),
      );
    } catch (e) {
      emit(state.copyWith(loading: false, error: _messageFromError(e)));
    }
  }

  Future<void> _onDeviceTokenSyncRequested(
    ParentDeviceTokenSyncRequested event,
    Emitter<ParentState> emit,
  ) async {
    if (state.token == null || event.deviceToken.trim().isEmpty) return;
    try {
      await repository.updateDeviceToken(
        token: state.token!,
        deviceToken: event.deviceToken,
      );
    } catch (_) {}
  }
}
