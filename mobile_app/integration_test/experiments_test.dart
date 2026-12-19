// Runs experiments E1–E4 on the emulator, unattended, with the same code the
// hidden Tester screen uses (SeedLoader, ExperimentRunner, SyncEngine).
// It replaces tapping the tester buttons; the measurements are the same.
//
// Needs, on the PC: the API on port 5000 (Development), Toxiproxy on 8474 with
// the proxy made by `py experiments\scripts\network_profile.py setup --upstream localhost:5000`
// (the app syncs through it on 10.0.2.2:8666). Profile build for timings:
//
//   flutter drive --profile -d emulator-5554 --driver=test_driver/integration_test.dart ^
//     --target=integration_test/experiments_test.dart --dart-define=EXP=E1-E3 --dart-define=RUNS=5
//
// Every sync writes one labelled sync_log row (label format: experiments/README.md).
// The rows are printed as `LBCSV|<csv row>` as soon as each configuration ends, so
// a crash later does not lose earlier results. E4 also prints `LBE4|...` summary rows.
// Failed runs stay in the log (success = 0) and failed configurations print `LBFAIL`.
// Synthetic data only.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:little_bloom/core/auth/auth_controller.dart';
import 'package:little_bloom/core/auth/secure_store.dart';
import 'package:little_bloom/core/constants/app_language.dart';
import 'package:little_bloom/core/network/api_client.dart';
import 'package:little_bloom/core/storage/app_database.dart';
import 'package:little_bloom/core/storage/schema.dart';
import 'package:little_bloom/core/sync/sync_engine.dart';
import 'package:little_bloom/core/sync/sync_strategy.dart';
import 'package:little_bloom/data/repositories/app_repositories.dart';
import 'package:little_bloom/features/tester/experiment_runner.dart';
import 'package:little_bloom/features/tester/seed_data.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

const host = 'http://10.0.2.2'; // the PC, seen from the emulator
const apiDirect = '$host:5000';
const viaProxy = '$host:8666';
const toxiproxy = '$host:8474';
const proxyName = 'littlebloom'; // network_profile.py PROXY

const only = String.fromEnvironment('EXP', defaultValue: 'E1-E3,E4'); // which tests to run
const runs = int.fromEnvironment('RUNS', defaultValue: 5);
const runsE4 = int.fromEnvironment('RUNS_E4', defaultValue: 3);
// Re-runs: only these E1-E3 configurations (comma-separated tags such as E2-n1000-c1-S2-4G).
const onlyTags = String.fromEnvironment('TAGS');

// Same values as experiments/scripts/network_profile.py PROFILES.
const profiles = {
  '4G': (latency: 50, jitter: 10, rate: 1500),
  '3G': (latency: 200, jitter: 50, rate: 200),
  '2G': (latency: 650, jitter: 150, rate: 30),
};

SyncStrategy strategyNamed(String n) => SyncStrategy.all.firstWhere((s) => s.name == n);

void out(String line) => debugPrint(line);

// ------------------------------------------------------------------ Toxiproxy

class Toxiproxy {
  Future<http.Response> _call(String method, String path, [Object? body]) async {
    final uri = Uri.parse('$toxiproxy$path');
    final headers = {'Content-Type': 'application/json'};
    final r = switch (method) {
      'GET' => await http.get(uri),
      'DELETE' => await http.delete(uri),
      _ => await http.post(uri, headers: headers, body: jsonEncode(body)),
    };
    if (r.statusCode >= 300) throw StateError('Toxiproxy $method $path: ${r.statusCode} ${r.body}');
    return r;
  }

  Future<void> enable(bool on) => _call('POST', '/proxies/$proxyName', {'enabled': on});

  /// Makes the proxy 8666 -> API 5000 if it is not there yet (same as network_profile.py setup).
  Future<void> ensureProxy() async {
    final r = await http.get(Uri.parse('$toxiproxy/proxies/$proxyName'));
    if (r.statusCode == 200) return;
    await _call('POST', '/proxies', {'name': proxyName, 'listen': '0.0.0.0:8666', 'upstream': 'localhost:5000', 'enabled': true});
  }

  /// `none` removes every toxic; otherwise latency + bandwidth in both directions.
  Future<void> profile(String name) async {
    await enable(true);
    final toxics = jsonDecode((await _call('GET', '/proxies/$proxyName/toxics')).body) as List;
    for (final t in toxics) {
      await _call('DELETE', '/proxies/$proxyName/toxics/${(t as Map)['name']}');
    }
    final pr = profiles[name];
    if (pr == null) return;
    for (final stream in ['upstream', 'downstream']) {
      await _call('POST', '/proxies/$proxyName/toxics', {
        'name': 'latency_$stream', 'type': 'latency', 'stream': stream, 'toxicity': 1.0,
        'attributes': {'latency': pr.latency, 'jitter': pr.jitter},
      });
      await _call('POST', '/proxies/$proxyName/toxics', {
        'name': 'bandwidth_$stream', 'type': 'bandwidth', 'stream': stream, 'toxicity': 1.0,
        'attributes': {'rate': pr.rate},
      });
    }
  }

  /// E4: cut every connection for [down] s, every [every] s, for [duration] s
  /// (same as network_profile.py drops). Returns the number of cuts.
  Future<int> drops({required int every, required int down, required int duration}) async {
    var cuts = 0;
    var elapsed = 0;
    while (elapsed + every <= duration) {
      await Future<void>.delayed(Duration(seconds: every - down));
      await enable(false);
      cuts++;
      await Future<void>.delayed(Duration(seconds: down));
      await enable(true);
      elapsed += every;
    }
    return cuts;
  }
}

// ------------------------------------------------------------------ server admin

class Admin {
  late String _token;

  Future<void> signIn() async {
    final api = ApiClient(baseUrl: apiDirect, tokenProvider: () => null);
    final otp = (await api.requestOtp('+94700000001')).data;
    final s = (await api.verifyOtp(otpRequestId: otp.otpRequestId, code: '000000', deviceId: 'exp-admin')).data;
    _token = s.accessToken;
  }

  Map<String, String> get _h => {'Authorization': 'Bearer $_token', 'Content-Type': 'application/json'};

  Future<void> reset() async {
    final r = await http.post(Uri.parse('$apiDirect/api/experiments/reset?keepSyncLog=true'), headers: _h);
    if (r.statusCode == 401) {
      await signIn();
      return reset();
    }
    if (r.statusCode >= 300) throw StateError('reset: ${r.statusCode} ${r.body}');
  }

  /// The server's own sync log (as server_admin.py csv), printed as LBSRV lines.
  Future<void> printServerLog(String tag) async {
    final r = await http.get(Uri.parse('$apiDirect/api/experiments/sync-log.csv'), headers: _h);
    for (final l in const LineSplitter().convert(r.body)) {
      out('LBSRV|$tag|$l');
    }
  }

  Future<Map<String, dynamic>> stats() async {
    final r = await http.get(Uri.parse('$apiDirect/api/experiments/stats'), headers: _h);
    if (r.statusCode == 401) {
      await signIn();
      return stats();
    }
    if (r.statusCode >= 300) throw StateError('stats: ${r.statusCode} ${r.body}');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }
}

// ------------------------------------------------------------------ phone

class Phone {
  Phone(this.name);
  final String name;
  late AppDatabase store;
  late AppRepositories repos;
  late ApiClient api;
  late AuthController auth;
  late SyncEngine engine;
  late ExperimentRunner runner;
  late String area;

  Future<void> open({required String baseUrl}) async {
    final path = p.join(await getDatabasesPath(), 'exp_${name}_${DateTime.now().millisecondsSinceEpoch}.db');
    store = await AppDatabase.open(path: path);
    repos = AppRepositories(store);
    api = ApiClient(baseUrl: baseUrl, tokenProvider: () => auth.session?.accessToken);
    auth = AuthController(store: store, secure: MemorySecureStore(), api: api, localData: store);
    await auth.load();
    api.onTokenExpired = auth.refreshSession;
    await auth.setLanguage(AppLanguage.english);
    auth.choosePath(SignInPath.staff);
    await auth.requestCode('+94700000002'); // dev PHM East
    await auth.verifyCode('000000');
    await auth.setPin('1357');
    area = auth.session!.user.areaId!;
    engine = SyncEngine(store: store, api: api);
    runner = ExperimentRunner(repos, engine);
  }

  Future<int> outbox() async =>
      Sqflite.firstIntValue(await store.db.rawQuery('SELECT COUNT(*) FROM ${Tables.outbox}')) ?? 0;

  /// Syncs with S3 on no added delay until the outbox is empty (not measured).
  Future<void> baseline(String tag) async {
    for (var i = 0; i < 8 && (await outbox()) > 0; i++) {
      await engine.syncNow(strategy: strategyNamed('S3'), runLabel: 'baseline-$tag');
    }
    if (await outbox() > 0) throw StateError('baseline sync did not empty the outbox');
  }

  int _printed = 0;

  /// Prints sync_log rows not printed yet.
  Future<void> flushLog() async {
    final lines = (await repos.syncLogs.toCsv()).trim().split('\n');
    if (_printed == 0) out('LBCSVHEAD|${lines.first}');
    for (final l in lines.skip(1 + _printed)) {
      out('LBCSV|$l');
    }
    _printed = lines.length - 1;
  }
}

/// The fields ExperimentRunner edits, per table, for the lost-update check.
const editedColumns = {
  'mothers': 'address',
  'maternal_visits': 'notes',
  'children': 'born_at',
  'growth_measurements': 'notes',
  'vaccinations': 'batch_no',
};

Future<Map<String, String?>> editedValues(AppDatabase db) async {
  final m = <String, String?>{};
  for (final MapEntry(key: table, value: col) in editedColumns.entries) {
    for (final r in await db.db.query(table, columns: ['id', col])) {
      m['$table/${r['id']}'] = r[col] as String?;
    }
  }
  return m;
}

// ------------------------------------------------------------------ tests

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final tox = Toxiproxy();
  final admin = Admin();

  Future<void> setUpPc() async {
    await admin.signIn();
    await tox.ensureProxy();
    await tox.profile('none');
  }

  /// One E1–E3 configuration, always from the same state (brief, steps 1–6).
  Future<void> config(Phone phone,
      {required String exp, required int records, required int percent, required String network}) async {
    for (final s in ['S1', 'S2', 'S3']) {
      final tag = '$exp-n$records-c$percent-$s-$network';
      if (onlyTags.isNotEmpty && !onlyTags.split(',').contains(tag)) continue;
      if (onlyTags.isNotEmpty) out('LBRERUN|$tag');
      final started = DateTime.now();
      try {
        await admin.reset();
        await tox.profile('none');
        phone.api.networkProfile = null;
        await phone.store.resetForExperiment();
        final made = await SeedLoader(phone.repos).load(records, areaId: phone.area);
        await phone.baseline(tag);
        await tox.profile(network);
        phone.api.networkProfile = network;
        final results = await phone.runner.run(RunPlan(
            experiment: exp, strategy: strategyNamed(s), network: network, changedPercent: percent, runs: runs));
        final failed = results.where((r) => !r.success).length;
        out('LBCONFIG|$tag|seeded $made|runs ${results.length}|failed $failed|'
            '${DateTime.now().difference(started).inSeconds} s');
      } catch (e) {
        out('LBFAIL|$tag|${e.toString().split('\n').first}');
      } finally {
        await phone.flushLog();
        await tox.profile('none');
      }
    }
  }

  if (only.split(',').contains('E1-E3')) testWidgets('E1-E3', (tester) async {
    await setUpPc();
    final phone = Phone('e123');
    await phone.open(baseUrl: viaProxy);
    out('LBINFO|runs per setting $runs');
    // Fast settings first; 5,000 records and 2G last (slowest), as the brief asks.
    await config(phone, exp: 'E1', records: 50, percent: 10, network: '4G');
    await config(phone, exp: 'E1', records: 500, percent: 10, network: '4G');
    for (final c in [1, 10, 50]) {
      await config(phone, exp: 'E2', records: 1000, percent: c, network: '4G');
    }
    await config(phone, exp: 'E3', records: 1000, percent: 10, network: '4G');
    await config(phone, exp: 'E3', records: 1000, percent: 10, network: '3G');
    await config(phone, exp: 'E1', records: 5000, percent: 10, network: '4G');
    await config(phone, exp: 'E3', records: 1000, percent: 10, network: '2G');
    await admin.printServerLog('E1-E3');
    out('LBDONE|E1-E3');
  }, timeout: Timeout.none);

  if (only.split(',').contains('E4')) testWidgets('E4', (tester) async {
    await setUpPc();
    final phone = Phone('e4');
    await phone.open(baseUrl: viaProxy);
    final verifier = Phone('e4verify');
    await verifier.open(baseUrl: apiDirect);
    out('LBE4HEAD|label,strategy,cut_every_s,cuts,edited,syncs,failed_syncs,retries,recovery_ms,'
        'outbox_left,ops_saved,history_rows,duplicates,lost_updates');
    out('LBINFO|E4 runs per setting $runsE4');

    for (final every in [10, 5, 2]) {
      for (final s in ['S1', 'S2', 'S3']) {
        for (var r = 1; r <= runsE4; r++) {
          final label = 'E4-n1000-c10-$s-3G-d$every-r$r';
          try {
            await admin.reset();
            await tox.profile('none');
            phone.api.networkProfile = null;
            await phone.store.resetForExperiment();
            await SeedLoader(phone.repos).load(1000, areaId: phone.area);
            await phone.baseline(label);
            final before = await admin.stats();

            await tox.profile('3G');
            phone.api.networkProfile = '3G';
            final edited = await phone.runner.editPercent(10, label, run: r);

            // Cuts for 120 s while the phone keeps syncing, then plain 3G until the outbox is empty.
            final t0 = DateTime.now();
            var cutsDone = false;
            final cutsF = tox.drops(every: every, down: 1, duration: 120).whenComplete(() => cutsDone = true);
            var syncs = 0, failed = 0, retries = 0;
            int? recoveryMs;
            var plain3G = false;
            var i = 0;
            while (recoveryMs == null && DateTime.now().difference(t0).inMinutes < 30) {
              i++;
              final res = await phone.engine.syncNow(strategy: strategyNamed(s), runLabel: '$label-a$i');
              if (res != null) {
                syncs++;
                retries += res.log.retries;
                if (!res.success) failed++;
              }
              if (await phone.outbox() == 0 && (res?.success ?? false)) {
                recoveryMs = DateTime.now().difference(t0).inMilliseconds;
              } else if (cutsDone && !plain3G) {
                await tox.profile('3G'); // brief: cuts over, set 3G and Send now until the outbox is empty
                plain3G = true;
              }
            }
            final cuts = await cutsF;
            await tox.profile('none');

            final after = await admin.stats();
            final ops = (after['processedOperations'] as int) - (before['processedOperations'] as int);
            final hist = (after['historyRows'] as int) - (before['historyRows'] as int);
            // A change saved twice would add a history row without a new processed operation.
            final duplicates = hist - ops;

            // Lost updates: phone values that the server does not hold (fresh pull on another device).
            await verifier.store.resetForExperiment();
            await verifier.engine.syncNow(strategy: strategyNamed('S3'), runLabel: 'verify-$label');
            final mine = await editedValues(phone.store);
            final server = await editedValues(verifier.store);
            final lost = mine.entries.where((e) => (e.value ?? '').contains(label) && server[e.key] != e.value).length;

            out('LBE4|$label,$s,$every,$cuts,$edited,$syncs,$failed,$retries,${recoveryMs ?? -1},'
                '${await phone.outbox()},$ops,$hist,$duplicates,$lost');
          } catch (e) {
            out('LBFAIL|$label|${e.toString().split('\n').first}');
            try {
              await tox.enable(true);
              await tox.profile('none');
            } catch (_) {}
          } finally {
            await phone.flushLog();
          }
        }
      }
    }
    await admin.printServerLog('E4');
    out('LBDONE|E4');
  }, timeout: Timeout.none);
}
