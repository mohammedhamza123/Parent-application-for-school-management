import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_core/firebase_core.dart';

import 'core/network/api_client.dart';
import 'core/services/push_notification_service.dart';
import 'core/services/session_storage.dart';
import 'core/theme/app_theme.dart';
import 'features/parent/data/parent_repository.dart';
import 'features/parent/presentation/bloc/parent_bloc.dart';
import 'features/parent/presentation/pages/parent_home_page.dart';

const _apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (PushNotificationService.instance.isSupportedPlatform) {
    await Firebase.initializeApp();
    await PushNotificationService.instance.initialize();
  }
  final apiClient = ApiClient(baseUrl: _resolveApiBaseUrl());
  runApp(
    ParentApp(
      repository: ParentRepository(apiClient),
      sessionStorage: SessionStorage(),
    ),
  );
}

String _resolveApiBaseUrl() {
  if (_apiBaseUrlOverride.isNotEmpty) {
    return _apiBaseUrlOverride;
  }

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:8000/api/v1';
  }

  return 'http://127.0.0.1:8000/api/v1';
}

class ParentApp extends StatelessWidget {
  const ParentApp({
    super.key,
    required this.repository,
    required this.sessionStorage,
  });

  final ParentRepository repository;
  final SessionStorage sessionStorage;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ParentBloc(repository, sessionStorage)
            ..add(const ParentSessionRestoreRequested()),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'بوابة ولي الأمر',
        theme: AppTheme.light(),
        home: const ParentHomePage(),
      ),
    );
  }
}
