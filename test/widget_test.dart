// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:parent/core/services/session_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:parent/core/network/api_client.dart';
import 'package:parent/features/parent/data/parent_repository.dart';
import 'package:parent/main.dart';

void main() {
  testWidgets('parent app renders login actions', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ParentApp(
        repository: ParentRepository(
          ApiClient(baseUrl: 'http://localhost:8000/api/v1'),
        ),
        sessionStorage: SessionStorage(),
      ),
    );

    await tester.pump();

    expect(find.text('بوابة ولي الأمر'), findsOneWidget);
    expect(find.text('دخول ولي الأمر'), findsOneWidget);
  });
}
