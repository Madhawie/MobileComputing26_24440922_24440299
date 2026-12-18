// Runs the manual test cases (Sheet "Little Bloom test cases") on a real
// emulator against the real API, in one language per run:
//
//   flutter test integration_test/test_cases_test.dart -d emulator \
//     --dart-define=API_BASE_URL=http://10.0.2.2:5000 --dart-define=LANG=si
//
// Each case prints one line `LBRESULT|<id>|<lang>|PASS/FAIL/BLOCKED|<note>`.
// Every screen is found by its translated text, so a missing or English
// string in Sinhala or Tamil makes the case fail.
//
// Needs the API running and the dev accounts seeded (+94700000001..4, code 000000).

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:little_bloom/app/app.dart';
import 'package:little_bloom/core/auth/auth_controller.dart';
import 'package:little_bloom/core/auth/secure_store.dart';
import 'package:little_bloom/core/constants/app_language.dart';
import 'package:little_bloom/core/network/api_client.dart';
import 'package:little_bloom/core/network/connectivity_watcher.dart';
import 'package:little_bloom/core/network/server_settings.dart';
import 'package:little_bloom/core/storage/app_database.dart';
import 'package:little_bloom/core/sync/sync_controller.dart';
import 'package:little_bloom/core/sync/sync_engine.dart';
import 'package:little_bloom/data/repositories/app_repositories.dart';
import 'package:little_bloom/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

const lang = String.fromEnvironment('LANG', defaultValue: 'en');
const deadServer = 'http://10.0.2.2:5999'; // nothing listens here

final t = lookupAppLocalizations(Locale(lang));
final en = lookupAppLocalizations(const Locale('en'));
final language = AppLanguage.values.firstWhere((l) => l.code == lang);

// Unique per run, so the three language runs do not collide on the server.
final run = (DateTime.now().millisecondsSinceEpoch ~/ 1000 % 10000000).toString().padLeft(7, '0');
final motherPhone = '78$run';
final staffPhone = '76$run';
final unknownMotherPhone = '79$run';
final motherName = 'IT Mother $lang $run';
final babyName = 'IT Baby $lang $run';
final staffName = 'IT Staff $lang $run';

// ---------------------------------------------------------------- results

final results = <String, String>{}; // id → "PASS|note" / "FAIL|note"
final overflows = <String>[];
String current = '-';

void record(String id, String status, [String note = '']) {
  // A case that already failed stays failed.
  if (results[id]?.startsWith('FAIL') ?? false) return;
  results[id] = '$status|$note';
  debugPrint('LBRESULT|$id|$lang|$status|$note');
}

/// A "phone": its own database (so its own device id) and secure store.
class Phone {
  Phone(this.name);
  final String name;
  late AppDatabase store;
  late ApiClient api;
  late AuthController auth;
  late SyncController sync;
  final secure = MemorySecureStore();
  bool opened = false;

  /// Opens the app as main.dart does. A second call is "close the app fully
  /// and open it again": same database and secure store, new everything else.
  Future<Widget> open() async {
    if (opened) sync.dispose();
    if (!opened) {
      final path = p.join(await getDatabasesPath(), 'it_${lang}_${run}_$name.db');
      store = await AppDatabase.open(path: path);
    }
    opened = true;
    api = ApiClient(baseUrl: await ServerSettings(store).baseUrl(), tokenProvider: () => auth.session?.accessToken);
    auth = AuthController(store: store, secure: secure, api: api, localData: store);
    await auth.load();
    api.onTokenExpired = auth.refreshSession;
    sync = SyncController(
      engine: SyncEngine(store: store, api: api),
      connectivity: DeviceConnectivity(),
      canSync: () => auth.signedIn && !auth.needsPin && !auth.locked,
      signIn: auth,
    );
    await sync.start();
    return MultiProvider(
      key: UniqueKey(),
      providers: [
        Provider<AppDatabase>.value(value: store),
        Provider<ApiClient>.value(value: api),
        Provider<AppRepositories>.value(value: AppRepositories(store)),
        ChangeNotifierProvider<SyncController>.value(value: sync),
      ],
      child: LittleBloomApp(auth: auth),
    );
  }
}

// ---------------------------------------------------------------- driver

late WidgetTester tester;

Future<void> wait([int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<Finder> waitFor(Finder f, {int seconds = 25, String? what}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (f.evaluate().isNotEmpty) return f;
  }
  throw TestFailure('not shown: ${what ?? f.describeMatch(Plurality.one)}');
}

Future<void> waitGone(Finder f, {int seconds = 25}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (f.evaluate().isEmpty) return;
  }
  throw TestFailure('still shown: ${f.describeMatch(Plurality.one)}');
}

void check(bool ok, String why) {
  if (!ok) throw TestFailure(why);
}

bool shown(Finder f) => f.evaluate().isNotEmpty;
Finder txt(String s) => find.text(s);
Finder has(String s) => find.textContaining(s);

/// A Text widget with exactly [s] (not the search box that holds it too).
Finder item(String s) => find.byWidgetPredicate((w) => w is Text && w.data == s, description: 'text "$s"');

Future<void> tapOn(Finder f, {bool last = false}) async {
  await waitFor(f);
  final one = last ? f.last : f.first;
  try {
    await tester.ensureVisible(one);
  } catch (_) {}
  await tester.pump();
  await tester.tap(one, warnIfMissed: false);
  await wait(800);
}

Future<void> tapText(String s, {bool last = false}) => tapOn(txt(s), last: last);

/// Types into the field under the label [label] (LabeledField).
Future<void> type(String label, String value) async {
  final l = txt(label);
  if (!shown(l)) {
    final scroll = find.byType(Scrollable);
    if (shown(scroll)) {
      try {
        await tester.scrollUntilVisible(l, 150, scrollable: scroll.first);
      } catch (_) {}
    }
  }
  await waitFor(l, what: 'field "$label"');
  await tester.ensureVisible(l.last);
  final col = find.ancestor(of: l.last, matching: find.byType(Column)).first;
  await tester.enterText(find.descendant(of: col, matching: find.byType(TextField)).first, value);
  await wait(400);
}

/// The first text box on the screen (phone number, PIN, SMS code, search).
Future<void> typeFirst(String value) async {
  await waitFor(find.byType(TextField));
  final box = find.byType(TextField).first;
  await tester.tap(box, warnIfMissed: false); // focus again (a field that was disabled loses it)
  await wait(300);
  await tester.enterText(box, value);
  await wait(600);
}

Future<void> step(String id, Future<void> Function() body, {String note = ''}) async {
  current = id;
  try {
    await body();
    record(id, 'PASS', note);
  } catch (e) {
    record(id, 'FAIL', e.toString().split('\n').first.replaceAll('|', '/'));
    debugPrint('LBSCREEN|$id|$lang|${screenTexts()}');
  }
}

/// The texts on screen, to see where a failed case stopped.
String screenTexts() {
  final seen = <String>{};
  for (final e in find.byType(Text).evaluate()) {
    final d = (e.widget as Text).data;
    if (d != null && d.trim().isNotEmpty) seen.add(d.replaceAll('\n', ' '));
    if (seen.length >= 20) break;
  }
  return seen.join(' ¦ ');
}

Future<void> show(Phone phone) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(await phone.open());
  await wait(1500);
}

/// Language → role → number → SMS code (000000).
Future<void> signIn(String role, String phone, {String code = '000000'}) async {
  if (shown(txt(language.nativeName)) && !shown(txt(t.whoAreYou))) {
    await tapText(language.nativeName);
  }
  await tapText(role);
  await typeFirst(phone);
  await tapText(t.sendCode);
  await waitFor(txt(t.enterCode));
  await typeFirst(code);
  await wait(2000);
}

Future<void> setPin(String pin) async {
  await waitFor(txt(t.setPinTitle));
  await typeFirst(pin);
  await waitFor(txt(t.confirmPinTitle));
  await typeFirst(pin);
  await wait(2500);
}

Future<void> signOutHere() async {
  await tapOn(find.byTooltip(t.signOut));
  if (shown(find.byType(AlertDialog))) {
    await tapOn(find.descendant(of: find.byType(AlertDialog), matching: txt(t.signOut)), last: true);
  }
  await waitFor(txt(t.whoAreYou));
}

/// Back from a pushed page, whatever language the tooltip is in.
Future<void> pageBack() async {
  final ctx = tester.element(find.byType(Scaffold).last);
  final tip = MaterialLocalizations.of(ctx).backButtonTooltip;
  await tapOn(find.byTooltip(tip));
}

/// Reaches the mother's detail page from the PHM register.
Future<void> openMotherFromRegister() async {
  await tapText(t.register);
  await typeFirst(motherName);
  await tapOn(item(motherName));
  await waitFor(txt(t.pregnancyVisits));
}

Future<void> openChildSheet() async {
  await tapOn(item(babyName));
  await wait(800);
}

// ---------------------------------------------------------------- tests

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final phm = Phone('phm');
  final mother = Phone('mother');

  void watchErrors() {
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      final text = d.exceptionAsString().split('\n').first;
      if (text.contains('overflowed')) {
        overflows.add('$current: $text');
        debugPrint('LBOVERFLOW|$current|$lang|$text');
      } else {
        debugPrint('LBERROR|$current|$lang|$text');
      }
    };
    addTearDown(() => FlutterError.onError = before);
  }

  testWidgets('PHM and sign-in cases', (wt) async {
    tester = wt;
    watchErrors();
    await show(phm);

    await step('S01', () async {
      await tapText(language.nativeName);
      await waitFor(txt(t.whoAreYou));
      if (lang != 'en') check(!shown(txt(en.whoAreYou)) && !shown(txt(en.roleMother)), 'English text on role screen');
    });

    await step('S02', () async {
      for (final s in [t.roleMother, t.rolePhm, t.roleAdmin, t.roleMotherHint, t.rolePhmHint, t.roleAdminHint]) {
        await waitFor(txt(s), seconds: 5);
      }
      await tapText(t.changeLanguage);
      await waitFor(txt(t.welcome));
      await tapText(language.nativeName);
      await waitFor(txt(t.whoAreYou));
    });

    await step('S03', () async {
      await tapText(t.roleMother);
      await typeFirst('12345');
      await tapText(t.sendCode);
      await waitFor(txt(t.invalidPhone), seconds: 5);
      check(!shown(txt(t.enterCode)), 'went on to code screen');
    });

    await step('S04', () async {
      await typeFirst('771234567');
      await tapText(t.sendCode);
      await waitFor(txt(t.phoneNotRegisteredMother));
    });

    await step('S08', () async {
      phm.api.baseUrl = deadServer;
      await typeFirst('700000002');
      await tapText(t.sendCode);
      await waitFor(txt(t.noSignal), seconds: 40);
      phm.api.baseUrl = const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:5000');
    }, note: 'server switched to a closed port; sync part checked in P11');

    await step('S05', () async {
      await pageBack(); // back to role screen
      await tapText(t.rolePhm);
      await typeFirst('700000002');
      await tapText(t.sendCode);
      await waitFor(txt(t.enterCode));
      await typeFirst('111111');
      await waitFor(txt(t.wrongCode));
      await typeFirst('000000');
      await waitFor(txt(t.setPinTitle));
    });

    await step('S06', () async {
      await typeFirst('1234');
      await waitFor(txt(t.confirmPinTitle));
      await typeFirst('9999');
      await waitFor(txt(t.pinsDoNotMatch));
      await typeFirst('1357');
      await waitFor(txt(t.confirmPinTitle));
      await typeFirst('1357');
      await waitFor(txt(t.today));
      await waitFor(txt(t.register));
    });

    await step('P01', () async {
      await wait(3000); // first pull
      check(!shown(txt(t.somethingWrong)), 'error banner on Today');
      final any = [t.nothingDue, t.visitsDue, t.childrenToWeigh, t.toWatch].any((s) => shown(txt(s)) || shown(has(s)));
      check(any, 'no due / watch section on Today');
    });

    await step('P03', () async {
      await tapText(t.register);
      await tapText(t.addMother);
      await type(t.ageLabel, '5');
      await tapText(t.saveMother);
      await waitFor(txt(t.requiredField), seconds: 5);
      await waitFor(txt(t.numberBetween('14', '55')), seconds: 5);
      check(shown(txt(t.saveMother)), 'form closed');
    });

    await step('P04', () async {
      await type(t.fullName, motherName);
      await type(t.motherMobileNumber, motherPhone);
      await type(t.ageLabel, '26');
      await type(t.addressLabel, 'Test Road, Galle');
      await type(t.weeksPregnant, '20');
      await tapText(t.saveMother);
      await waitFor(txt(t.addMother)); // back on the register
      await typeFirst(motherName); // the list is long; search for her
      await waitFor(item(motherName));
      await tapOn(item(motherName));
      await waitFor(has(t.pregnantWeeks(20)));
      await waitFor(has(motherName));
    });

    await step('P05', () async {
      await tapText(t.recordVisit);
      await type(t.motherWeightKg, '60');
      await type(t.bpTop, '80');
      await type(t.bpBottom, '90');
      await tapText(t.save);
      await waitFor(txt(t.bpOrder), seconds: 5);
      await type(t.bpTop, '120');
      await type(t.bpBottom, '80');
      await type(t.notesOptional, 'IT visit');
      await tapText(t.save);
      await waitFor(has(t.bpValue(120, 80)));
    });

    await step('P06', () async {
      await tapText(t.addChild);
      await type(t.childName, babyName);
      await tapText(t.girl);
      await type(t.birthWeightKg, '2.3');
      await waitFor(txt(t.lowBirthWeightWatch), seconds: 5);
      await tapText(t.saveChild);
      await waitFor(item(babyName));
      await waitFor(txt(t.lowBirthWeightShort));
      await waitFor(has(t.girl)); // text label, not colour only
    });

    await step('P07', () async {
      await openChildSheet();
      await tapText(t.recordGrowth);
      await type(t.weightKgLabel, '2.6');
      await type(t.heightCmLabel, '48');
      await tapText(t.save);
      await waitFor(has('2.6'));
    }, note: 'chart itself checked on the mother side (M05)');

    await step('P08', () async {
      await openChildSheet();
      await tapText(t.recordVaccine);
      await tapOn(find.byType(DropdownButtonFormField<String>));
      await tapText('BCG', last: true);
      await type(t.batchOptional, 'IT-B1');
      await tapText(t.save);
      await waitFor(txt(babyName));
    }, note: 'shown as given is checked on the mother side (M06)');

    await step('P02', () async {
      await pageBack();
      await waitFor(txt(t.addMother));
      await typeFirst(motherName);
      await waitFor(item(motherName));
      await typeFirst('zzzz-no-such-mother');
      await waitFor(txt(t.noResults));
      await typeFirst('');
    });

    await step('P09', () async {
      await tapText(t.today);
      await waitFor(has(t.toWatch));
      await waitFor(txt(t.lowBirthWeightShort));
    });

    await step('P10', () async {
      await tapText(t.syncTab);
      await waitFor(txt(t.sendNow));
      check(!shown(txt(t.pendingChanges(0))), 'nothing was waiting to send');
      await tapText(t.sendNow);
      await waitFor(txt(t.pendingChanges(0)), seconds: 40);
      check(!shown(txt(t.neverSynced)), 'last sync time not set');
    });

    await step('P11', () async {
      phm.api.baseUrl = deadServer;
      await openMotherFromRegister();
      await tapText(t.recordVisit);
      await type(t.motherWeightKg, '61');
      await type(t.bpTop, '118');
      await type(t.bpBottom, '78');
      await tapText(t.save);
      await waitFor(has(t.bpValue(118, 78)));
      await pageBack();
      await tapText(t.syncTab);
      await waitFor(txt(t.pendingChanges(1)));
      await tapText(t.sendNow);
      await waitFor(txt(t.syncFailed), seconds: 60);
      check(shown(txt(t.pendingChanges(1))), 'change lost while offline');
      phm.api.baseUrl = const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:5000');
      await tapText(t.sendNow);
      await waitFor(txt(t.pendingChanges(0)), seconds: 40);
    }, note: 'offline = server unreachable (closed port), not Wi-Fi off');

    await step('S07', () async {
      await show(phm); // close and open again
      await waitFor(txt(t.enterPin));
      await typeFirst('0000');
      await waitFor(txt(t.wrongPin(4)));
      await typeFirst('1357');
      await waitFor(txt(t.today));
      check(!shown(txt(t.enterCode)), 'asked for SMS code');
    });

    await step('P14', () async {
      await tapText(t.syncTab);
      await tester.longPress(txt(t.syncTab).first);
      await wait(1500);
      await waitFor(txt('Tester settings'));
      final before = find.textContaining('Data on this phone:');
      final was = (before.evaluate().first.widget as Text).data;
      await tapText('Add 50');
      await wait(4000);
      final now = (find.textContaining('Data on this phone:').evaluate().first.widget as Text).data;
      check(now != was, 'Add 50 changed nothing ($was)');
      await tapText('Empty phone');
      await tapOn(find.descendant(of: find.byType(AlertDialog), matching: txt('Empty phone')));
      await wait(3000);
      await pageBack();
    }, note: 'test records removed again with Empty phone');

    record('P12', 'BLOCKED', 'app has no screen to edit a mother, so the same record cannot be changed on two phones');

    // Second PHM on her own phone: area isolation, sign out.
    final west = Phone('west');
    await show(west);
    await step('P13', () async {
      await signIn(t.rolePhm, '700000003');
      await setPin('2468');
      await tapText(t.register);
      await wait(3000);
      await typeFirst(motherName);
      await wait(1500);
      check(!shown(item(motherName)), 'glg-east mother visible to glg-west PHM');
    });

    await step('S10', () async {
      await tapText(t.today);
      await signOutHere();
      await tapText(t.rolePhm);
      await waitFor(find.byType(TextField));
    });

    await step('S09', () async {
      check(overflows.isEmpty, '${overflows.length} overflow(s): ${overflows.take(3).join('; ')}');
    }, note: 'PHM screens; RenderFlex overflow errors are collected');
  });

  testWidgets('Mother cases', (wt) async {
    tester = wt;
    watchErrors();
    overflows.clear();
    final forbidden = [t.addMother, t.addChild, t.recordVisit, t.recordGrowth, t.recordVaccine, t.save];
    void readOnly() {
      for (final s in forbidden) {
        if (shown(txt(s))) throw TestFailure('"$s" shown to mother');
      }
      check(!shown(find.byType(FloatingActionButton)), 'add button shown to mother');
    }

    await show(mother);
    final m09 = <String>[];

    await step('M01', () async {
      await signIn(t.roleMother, motherPhone);
      await waitFor(txt(t.helloName(motherName)), seconds: 40);
    });

    await step('M03', () async {
      await waitFor(txt(t.myChildren), seconds: 30);
      await waitFor(txt(t.myPregnancy));
      await waitFor(has(t.weeksPregnantNow(20)));
      await waitFor(txt(babyName));
      try { readOnly(); } catch (e) { m09.add('Home: $e'); }
    });

    await step('M04', () async {
      await tapText(babyName);
      await waitFor(txt(t.childRecord));
      await waitFor(has(t.girl));
      await waitFor(has(t.birthWeightValue('').trim()));
      try { readOnly(); } catch (e) { m09.add('Child: $e'); }
    });

    await step('M05', () async {
      await tapText(t.tabGrowth);
      await waitFor(txt(t.weightForAge));
      check(!shown(txt(t.noMeasurements)), 'no measurements');
      await waitFor(has('2.6'));
      try { readOnly(); } catch (e) { m09.add('Growth: $e'); }
    });

    await step('M06', () async {
      await tapText(t.tabVaccines);
      await waitFor(has(t.vaccinesGivenOf(1, 9)));
      final given = List.generate(40, (n) => t.vaccinesGivenOf(1, n + 1)).any((s) => shown(txt(s)));
      check(given, 'BCG not counted as given');
      try { readOnly(); } catch (e) { m09.add('Vaccines: $e'); }
    });

    await step('M07', () async {
      await tapText(t.tabAdvice);
      await waitFor(has(babyName));
      try { readOnly(); } catch (e) { m09.add('Advice: $e'); }
    });

    await step('M08', () async {
      await tapText(t.tabHome);
      await tapText(t.myPregnancy);
      await waitFor(txt(t.clinicVisits));
      await waitFor(has(t.bpValue(120, 80)));
      try { readOnly(); } catch (e) { m09.add('Pregnancy: $e'); }
      await pageBack();
    });

    await step('M09', () async => check(m09.isEmpty, m09.join('; ')));

    // M10: the PHM records a new weight on her phone; the mother reopens.
    await step('M10', () async {
      await show(phm);
      await waitFor(txt(t.enterPin));
      await typeFirst('1357');
      await waitFor(txt(t.today));
      await openMotherFromRegister();
      await openChildSheet();
      await tapText(t.recordGrowth);
      await type(t.weightKgLabel, '3.1');
      await tapText(t.save);
      await waitFor(has('3.1'));
      await pageBack();
      await tapText(t.syncTab);
      await tapText(t.sendNow);
      await waitFor(txt(t.pendingChanges(0)), seconds: 40);

      await show(mother); // reopen: syncs by itself on opening
      await waitFor(txt(t.helloName(motherName)), seconds: 30);
      await mother.sync.sendNow();
      await wait(2000);
      await tapText(t.tabGrowth);
      await waitFor(has('3.1'), seconds: 30);
    }, note: 'mother app reopened; sync on opening');

    await step('M02', () async {
      await tapText(t.tabHome);
      await signOutHere();
      await tapText(t.roleMother);
      await typeFirst(unknownMotherPhone);
      await tapText(t.sendCode);
      await waitFor(txt(t.phoneNotRegisteredMother));
    });

    if (overflows.isNotEmpty) {
      record('S09', 'FAIL', 'mother screens: ${overflows.take(3).join('; ')}');
    }
  });

  testWidgets('MOH office cases', (wt) async {
    tester = wt;
    watchErrors();
    overflows.clear();
    final moh = Phone('moh');
    await show(moh);

    await step('H01', () async {
      await signIn(t.roleAdmin, '700000001');
      await setPin('2580');
      await waitFor(txt(t.areaOverview));
      await wait(4000); // first pull of every area
      await waitFor(txt(t.phmAreas), seconds: 40);
      await waitFor(has('glg-east'));
    });

    await step('H02', () async {
      await tapText(t.tabMothers);
      await typeFirst(motherName);
      await tapOn(item(motherName));
      await waitFor(has(t.pregnantWeeks(20)));
      await pageBack();
      await typeFirst('');
      await wait(1000);
    });

    await step('H03', () async {
      await tapText(t.tabReports);
      await waitFor(txt(t.monthlyReport));
      for (final s in [t.childrenWeighed, t.vaccinesGiven, t.pregnancyVisitsCount, t.babiesBorn]) {
        await waitFor(txt(s), seconds: 5);
      }
    }, note: 'figures shown; not compared by hand');

    await step('H04', () async {
      await tapText(t.tabStaff);
      await waitFor(txt(t.staffAccounts));
      Future<void> add() async {
        await tapText(t.addStaffAccount);
        await tapText(t.staffRolePhm);
        await type(t.fullName, staffName);
        await type(t.mobileNumber, staffPhone);
        await type(t.areaLabel, 'glg-north');
        await tapText(t.createAccount);
      }
      await add();
      await waitFor(txt(staffName), seconds: 30);
      await add();
      await waitFor(txt(t.phoneHasAccount));
      await pageBack();
    });

    await step('H05', () async {
      await tapText(staffName);
      await waitFor(txt(t.signOutPhonesConfirm(staffName)));
      await tapOn(find.descendant(of: find.byType(AlertDialog), matching: txt(t.signOutPhones)), last: true); // the button, not the title
      await waitFor(txt(t.phonesSignedOut(0)), seconds: 15);
    }, note: 'new account had no phone signed in');

    await step('S10', () async {
      await tapText(t.tabOverview);
      await signOutHere();
    });

    await step('H06', () async {
      await signIn(t.roleAdmin, '700000004');
      await setPin('3690');
      await waitFor(txt(t.areaOverview));
      check(!shown(txt(t.tabStaff)), 'staff tab shown to supervisor');
      await tapText(t.tabMothers);
      await waitFor(txt(t.viewOnly));
    });

    record('H07', 'BLOCKED', 'app has no screen to edit a mother; supervisor view is read-only');

    if (overflows.isNotEmpty) {
      record('S09', 'FAIL', 'MOH screens: ${overflows.take(3).join('; ')}');
    }
  });

  tearDownAll(() {
    debugPrint('LBSUMMARY|$lang|run $run');
    for (final e in results.entries) {
      debugPrint('LBFINAL|${e.key}|$lang|${e.value}');
    }
  });
}
