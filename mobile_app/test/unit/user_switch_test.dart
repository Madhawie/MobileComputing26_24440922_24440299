import 'package:flutter_test/flutter_test.dart';
import 'package:little_bloom/core/auth/auth_controller.dart';
import 'package:little_bloom/core/constants/app_language.dart';
import 'package:little_bloom/core/network/api_client.dart';
import 'package:little_bloom/core/auth/pin_hasher.dart';
import 'package:little_bloom/core/auth/secure_store.dart';
import 'package:little_bloom/core/storage/app_database.dart';
import 'package:little_bloom/core/storage/schema.dart';
import 'package:little_bloom/data/models/models.dart';
import 'package:little_bloom/data/repositories/app_repositories.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_auth_api.dart';

/// A second user signing in on the same phone (synthetic data only).
void main() {
  sqfliteFfiInit();
  late AppDatabase db;
  late AppRepositories repos;
  late FakeAuthServer server;

  setUp(() async {
    db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    repos = AppRepositories(db);
    server = FakeAuthServer();
  });
  tearDown(() => db.close());

  AuthController newAuth() => AuthController(
    store: db,
    secure: MemorySecureStore(),
    api: ApiClient(baseUrl: 'http://test', client: server.client),
    localData: db,
    pinHasher: const PinHasher(iterations: 500),
  );

  Future<AuthController> signIn(
    String phone,
    SignInPath path, {
    AuthController? auth,
  }) async {
    final a = auth ?? newAuth();
    await a.setLanguage(AppLanguage.english);
    a.choosePath(path);
    await a.requestCode(phone);
    await a.verifyCode(fakeCode);
    return a;
  }

  Future<void> addMother() => repos.mothers.create(
    Mother(
      id: '',
      version: 0,
      updatedAt: DateTime.utc(2026, 12, 15),
      deviceId: 'd',
      fullName: 'Test Mother',
      phone: '+94700000101',
      age: 27,
      address: 'Test Road',
      areaId: 'glg-east',
      isPregnant: false,
      gestationWeeks: null,
      dueDate: null,
    ),
  );

  Future<void> sendAll() async => repos.outbox.remove(
    (await repos.outbox.pending()).map((e) => e.operationId).toList(),
  );

  test('same user signing in again keeps the records', () async {
    await signIn('+94700000002', SignInPath.staff);
    await addMother();
    await db.setMeta(MetaKeys.pullCursor, '42');

    await signIn('+94700000002', SignInPath.staff);
    expect(await repos.mothers.list(), hasLength(1));
    expect(await db.unsentCount(), 1);
    expect(await db.getMeta(MetaKeys.pullCursor), '42');
  });

  test(
    'another user: records, conflicts and cursor cleared; settings kept',
    () async {
      final phm = await signIn('+94700000002', SignInPath.staff);
      await addMother();
      await sendAll();
      await db.setMeta(MetaKeys.pullCursor, '42');
      await phm.signOut();

      await signIn('+94771234567', SignInPath.mother);
      expect(await repos.mothers.list(), isEmpty);
      expect(
        await db.getMeta(MetaKeys.pullCursor),
        isNull,
      ); // next pull starts from 0
      expect(await db.getMeta(MetaKeys.language), 'en');
      expect(await db.getMeta(MetaKeys.dataOwner), 'u-mother');
    },
  );

  test('another user with unsent changes: refused, nothing lost', () async {
    final phm = await signIn('+94700000002', SignInPath.staff);
    await addMother();
    await phm.signOut();

    final mother = newAuth();
    await expectLater(
      signIn('+94771234567', SignInPath.mother, auth: mother),
      throwsA(isA<OtherUserUnsent>().having((e) => e.count, 'count', 1)),
    );
    expect(mother.signedIn, isFalse);
    expect(await repos.mothers.list(), hasLength(1));
    expect(await db.unsentCount(), 1);

    // The PHM signs back in, sends, and then the mother can sign in.
    await signIn('+94700000002', SignInPath.staff);
    await sendAll();
    await signIn('+94771234567', SignInPath.mother, auth: mother);
    expect(mother.signedIn, isTrue);
  });
}
