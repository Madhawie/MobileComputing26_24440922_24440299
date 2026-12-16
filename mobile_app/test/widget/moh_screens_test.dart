import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:little_bloom/core/auth/auth_controller.dart';
import 'package:little_bloom/core/constants/app_language.dart';
import 'package:little_bloom/core/network/api_client.dart';
import 'package:little_bloom/features/phm/growth_record/growth_zone.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_auth_api.dart';
import '../helpers/mother_data.dart';
import '../helpers/test_app.dart';

/// MOH office screens through the real app and router. Synthetic records in
/// two areas of the test MOH (`glg`); a fake /api/staff for the admin.
/// Types into the labelled field (same helper as the PHM form tests).
Future<void> type(WidgetTester tester, String label, String text) async {
  final field = find.ancestor(of: find.text(label), matching: find.byType(Column)).first;
  await tester.enterText(find.descendant(of: field, matching: find.byType(TextField)), text);
  await tester.pump();
}

void main() {
  late List<Map<String, dynamic>> staff;
  late List<String?> clipboard;

  setUp(() {
    GrowthReference.clearCache();
    rootBundle.clear();
    clipboard = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'Clipboard.setData') clipboard.add((call.arguments as Map)['text'] as String?);
      return null;
    });
    staff = [
      {'id': 's1', 'name': 'Test PHM East', 'phone': '+94700000002', 'role': 'phm', 'areaId': 'glg-east',
        'isActive': true, 'createdAt': '2026-11-01T00:00:00Z'},
    ];
  });

  ApiClient staffApi() => ApiClient(
        baseUrl: 'http://test',
        client: MockClient((req) async {
          if (req.method == 'POST' && req.url.path == '/api/staff') {
            final b = jsonDecode(req.body) as Map<String, dynamic>;
            final created = {...b, 'id': 's${staff.length + 1}', 'isActive': true, 'createdAt': '2026-11-30T00:00:00Z'};
            staff.add(created);
            return http.Response(jsonEncode(created), 201);
          }
          return http.Response(jsonEncode(staff), 200);
        }),
      );

  Future<void> signedIn(WidgetTester tester, String phone) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final auth = makeAuth();
    await auth.setLanguage(AppLanguage.english);
    auth.choosePath(SignInPath.staff);
    await auth.requestCode(phone);
    await auth.verifyCode(fakeCode);
    await auth.setPin('2468');
    final repos = await openTestRepos(tester);
    await tester.runAsync(() async {
      await addTestFamily(repos, DateTime.now(), motherId: 'east-1', areaId: 'glg-east');
      await addTestFamily(repos, DateTime.now(), motherId: 'west-1', areaId: 'glg-west');
    });
    await tester.pumpWidget(testApp(auth, repos, api: staffApi()));
    await settleDb(tester);
  }

  testWidgets('admin: overview → mothers → report → staff, add a PHM', (tester) async {
    await signedIn(tester, '+94700000001');
    expect(find.text('Area overview'), findsOneWidget);
    expect(find.text('Children under 5'), findsOneWidget);
    expect(find.text('4'), findsOneWidget); // 2 girls + 2 boys
    expect(find.text('glg-east'), findsOneWidget);
    expect(find.text('glg-west'), findsOneWidget);
    expect(find.text('Staff'), findsOneWidget); // admins only

    await tester.tap(find.text('Mothers'));
    await settleDb(tester);
    expect(find.text('Add mother'), findsOneWidget);
    expect(find.text('Test Mother'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.pump();
    expect(find.text('No one found.'), findsOneWidget);

    await tester.tap(find.text('Reports'));
    await settleDb(tester);
    expect(find.text('Monthly report'), findsOneWidget);
    expect(find.text('Pregnancy visits'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Copy report (CSV)'), 300);
    await tester.tap(find.text('Copy report (CSV)'));
    await tester.pump();
    expect(clipboard.single, startsWith('moh,month,measure,value'));
    expect(find.textContaining('Report copied'), findsOneWidget);
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
    await tester.pump();

    await tester.tap(find.text('Staff'));
    await settleDb(tester);
    expect(find.text('Staff accounts'), findsOneWidget);
    expect(find.text('Test PHM East'), findsOneWidget);

    await tester.tap(find.text('Add staff account'));
    await settleDb(tester);
    await type(tester, 'Full name', 'Test PHM West');
    await type(tester, 'Mobile number', '71 000 0088');
    await tester.ensureVisible(find.widgetWithText(ActionChip, 'glg-west'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ActionChip, 'glg-west'));
    await tester.pump();
    await tester.tap(find.text('Create account'));
    await settleDb(tester);
    expect(staff.last, containsPair('areaId', 'glg-west'));
    expect(staff.last, containsPair('phone', '+94710000088'));
    expect(find.text('Test PHM West'), findsOneWidget);
  });

  testWidgets('supervisor: no Staff tab; mothers are view-only', (tester) async {
    await signedIn(tester, '+94700000004');
    expect(find.text('Area overview'), findsOneWidget);
    expect(find.text('Staff'), findsNothing);

    await tester.tap(find.text('Mothers'));
    await settleDb(tester);
    expect(find.text('Add mother'), findsNothing);
    expect(find.textContaining('View only'), findsOneWidget);

    await tester.tap(find.text('Test Mother').first);
    await settleDb(tester);
    expect(find.text('Test Girl'), findsOneWidget);
    expect(find.text('Add child'), findsNothing);
  });
}
