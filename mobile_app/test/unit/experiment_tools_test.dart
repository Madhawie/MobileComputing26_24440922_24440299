import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_bloom/core/storage/app_database.dart';
import 'package:little_bloom/core/storage/schema.dart';
import 'package:little_bloom/core/sync/backoff.dart';
import 'package:little_bloom/core/sync/sync_controller.dart';
import 'package:little_bloom/core/sync/sync_engine.dart';
import 'package:little_bloom/core/sync/sync_strategy.dart';
import 'package:little_bloom/data/models/models.dart';
import 'package:little_bloom/data/repositories/app_repositories.dart';
import 'package:little_bloom/features/tester/experiment_runner.dart';
import 'package:little_bloom/features/tester/results_export.dart';
import 'package:little_bloom/features/tester/seed_data.dart';
import 'package:little_bloom/features/tester/tester_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_connectivity.dart';
import '../helpers/fake_sync_server.dart';

final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

void main() {
  sqfliteFfiInit();
  final today = DateTime(2026, 11, 30);
  late AppDatabase store;
  late AppRepositories repos;
  late FakeSyncServer server;
  late SyncEngine engine;

  Future<AppRepositories> openRepos() async =>
      AppRepositories(await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath));

  setUp(() async {
    repos = await openRepos();
    store = repos.store;
    server = FakeSyncServer();
    engine = SyncEngine(store: store, api: server.client(), backoff: Backoff.none, sleep: (_) async {}, overlap: 0);
  });
  tearDown(() => store.close());

  Future<int> outboxCount() async => repos.outbox.pendingCount();

  group('seed data', () {
    test('50 records: whole families of 9, the last cut short, each queued once', () async {
      final made = await SeedLoader(repos, today: today).load(50, areaId: 'glg-east');
      final counts = await store.tableCounts();
      expect(made, 50);
      expect([for (final t in Tables.byEntity.values) counts[t]], [6, 12, 6, 16, 10]);
      expect(await outboxCount(), 50);
    });

    test('ids are UUIDs (the server needs them); parents are queued first', () async {
      await SeedLoader(repos, today: today).load(27, areaId: 'glg-east');
      final rows = await repos.outbox.pending();
      expect(rows.every((e) => _uuid.hasMatch(e.recordId)), isTrue);
      final kinds = rows.map((e) => e.entity).toList();
      expect(kinds.lastIndexOf('mother'), lessThan(kinds.indexOf('child')));
      expect(kinds.lastIndexOf('child'), lessThan(kinds.indexOf('growthMeasurement')));
    });

    test('same seed, same data; loading again adds new records without clashes', () async {
      await SeedLoader(repos, today: today).load(18, areaId: 'glg-east');
      final dir = await Directory.systemTemp.createTemp('lb_seed'); // a second, separate database
      final other = AppRepositories(await AppDatabase.open(factory: databaseFactoryFfi, path: '${dir.path}/b.db'));
      await SeedLoader(other, today: today).load(18, areaId: 'glg-east');
      final a = await repos.mothers.list(orderBy: 'id'), b = await other.mothers.list(orderBy: 'id');
      expect(a.map((m) => (m.id, m.fullName, m.phone)), b.map((m) => (m.id, m.fullName, m.phone)));
      await other.store.close();
      await dir.delete(recursive: true);

      await SeedLoader(repos, today: today).load(18, areaId: 'glg-east');
      final all = await repos.mothers.list();
      expect(all, hasLength(4));
      expect(all.map((m) => m.phone).toSet(), hasLength(4));
    });

    test('values stay inside the server\'s validation ranges', () async {
      await SeedLoader(repos, today: today).load(900, areaId: 'glg-east');
      for (final m in await repos.mothers.list()) {
        expect(m.age, inInclusiveRange(18, 40));
      }
      for (final v in await repos.visits.list()) {
        expect((v.bpSystolic, v.bpDiastolic).$1, inInclusiveRange(100, 135));
        expect(v.weightKg, inInclusiveRange(45, 90));
      }
      for (final c in await repos.children.list()) {
        expect(c.dateOfBirth.isBefore(today), isTrue);
      }
      for (final g in await repos.growth.list()) {
        expect(g.weightKg, inInclusiveRange(1.5, 25));
      }
      for (final x in await repos.vaccinations.list()) {
        expect(x.givenOn.isAfter(today), isFalse);
      }
    });
  });

  group('experiment runner', () {
    test('edits the given share of records through the outbox, same picks per run', () async {
      await SeedLoader(repos, today: today).load(50, areaId: 'glg-east');
      await engine.syncNow(); // baseline: everything on the server, outbox empty
      expect(await outboxCount(), 0);

      final runner = ExperimentRunner(repos, engine);
      expect(await runner.editPercent(10, 'a', run: 1), 5);
      final first = (await repos.outbox.pending()).map((e) => e.recordId).toSet();
      expect(first, hasLength(5));
      await engine.syncNow();
      await runner.editPercent(10, 'b', run: 1);
      expect((await repos.outbox.pending()).map((e) => e.recordId).toSet(), first);
    });

    test('runs N times: each run a labelled log row with only the changes sent', () async {
      await SeedLoader(repos, today: today).load(18, areaId: 'glg-east');
      await engine.syncNow();
      final api = server.client()..networkProfile = '3G';
      engine = SyncEngine(store: store, api: api, backoff: Backoff.none, sleep: (_) async {});
      final runs = <int>[];
      final results = await ExperimentRunner(repos, engine).run(
        const RunPlan(experiment: 'E2', strategy: DeltaSync(), network: '3G', changedPercent: 10, runs: 3),
        onRun: (i, _) => runs.add(i),
      );
      expect(runs, [1, 2, 3]);
      expect(results.map((r) => r.log.runLabel),
          ['E2-n18-c10-S2-3G-o0-r1', 'E2-n18-c10-S2-3G-o0-r2', 'E2-n18-c10-S2-3G-o0-r3']);
      expect(results.every((r) => r.log.changedCount == 2 && r.log.networkProfile == '3G' && r.success), isTrue);
    });

    test('order effect: after S1, an S2 run with overlap 50 re-downloads everything; overlap 0 only its own changes',
        () async {
      await SeedLoader(repos, today: today).load(18, areaId: 'glg-east');
      engine.overlap = 50; // as the app runs
      await engine.syncNow();
      final runner = ExperimentRunner(repos, engine);
      const s1 = RunPlan(experiment: 'E1', strategy: FullSync(), network: 'direct', changedPercent: 10, runs: 1);
      Future<int> s2Received(int overlap) async {
        await runner.run(s1); // S1 rewrites all 18 records on the server
        final r = await runner.run(RunPlan(
            experiment: 'E1', strategy: const DeltaSync(), network: 'direct', changedPercent: 10, runs: 1, overlap: overlap));
        return r.single.pull!.received;
      }

      expect(await s2Received(50), 18); // the window holds S1's 18 rewrites
      expect(await s2Received(0), 2); // only the 2 records it just sent
      expect(engine.overlap, 50); // normal syncs keep the safety overlap
    });

    test('fixed count: 10 records changed whatever the total; label says k10', () async {
      await SeedLoader(repos, today: today).load(50, areaId: 'glg-east');
      await engine.syncNow();
      final r = await ExperimentRunner(repos, engine).run(const RunPlan(
          experiment: 'E1', strategy: DeltaSync(), network: 'direct', changedPercent: 1, changedCount: 10, runs: 1));
      expect(r.single.log.runLabel, 'E1-n50-k10-S2-direct-o0-r1');
      expect(r.single.log.changedCount, 10);
    });

    test('fixed count larger than the data edits every record once', () async {
      await SeedLoader(repos, today: today).load(9, areaId: 'glg-east');
      await engine.syncNow();
      expect(await ExperimentRunner(repos, engine).editCount(10, 'x'), 9);
    });

    test('S1 sends every record even when 1 % changed', () async {
      await SeedLoader(repos, today: today).load(18, areaId: 'glg-east');
      await engine.syncNow();
      final r = await ExperimentRunner(repos, engine).run(
          const RunPlan(experiment: 'E1', strategy: FullSync(), network: 'direct', changedPercent: 1, runs: 1));
      expect(r.single.log.changedCount, 18);
    });
  });

  test('CSV is written next to the database for adb', () async {
    await engine.syncNow(runLabel: 'E1-test');
    final dir = await Directory.systemTemp.createTemp('lb_export');
    final file = await ResultsExport(repos.syncLogs, folder: () async => dir.path).save();
    expect(file.path, '${dir.path}/exports/sync_log.csv');
    final lines = (await file.readAsString()).trim().split('\n');
    expect(lines.first, SyncLog.csvHeader.join(','));
    expect(lines.last, contains('E1-test'));
    await dir.delete(recursive: true);
  });

  test('tester settings: network label goes in the header, server can change', () async {
    final api = server.client();
    final sync = SyncController(engine: engine, connectivity: FakeConnectivity(), canSync: () => true);
    final vm = TesterViewModel(repos: repos, api: api, sync: sync, areaId: 'glg-east');
    await vm.load();
    vm.setNetwork('2G');
    expect(api.networkProfile, '2G');
    vm.setNetwork('direct');
    expect(api.networkProfile, isNull);
    await vm.setServer('10.0.2.2:8666/');
    expect(api.baseUrl, 'http://10.0.2.2:8666');
    expect(await store.getMeta(MetaKeys.apiBaseUrl), 'http://10.0.2.2:8666');
    await vm.setStrategy(const FullSync());
    expect((await engine.strategy()).name, 'S1');
    sync.dispose();
  });
}
