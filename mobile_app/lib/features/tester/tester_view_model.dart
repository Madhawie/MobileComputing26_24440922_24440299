import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/server_settings.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/sync/sync_engine.dart';
import '../../core/sync/sync_strategy.dart';
import '../../data/repositories/app_repositories.dart';
import 'experiment_runner.dart';
import 'results_export.dart';
import 'seed_data.dart';

/// State of the hidden tester screen (design: Tester settings).
class TesterViewModel extends ChangeNotifier {
  TesterViewModel({
    required this.repos,
    required this.api,
    required this.sync,
    required this.areaId,
    ResultsExport? export,
  })  : runner = ExperimentRunner(repos, sync.engine),
        export = export ?? ResultsExport(repos.syncLogs);

  final AppRepositories repos;
  final ApiClient api;
  final SyncController sync;

  /// Seed records go in the signed-in PHM's area (the server checks it).
  final String areaId;
  final ExperimentRunner runner;
  final ResultsExport export;

  SyncEngine get engine => sync.engine;

  // Settings, chosen on the screen.
  SyncStrategy strategy = SyncStrategy.fallback;
  String network = 'direct';
  String experiment = 'E1';
  int changedPercent = 10;

  /// Set: edit this many records before each run instead of a percentage (E1).
  int? changedCount;
  int runs = 5;

  /// Pull overlap for measured runs: 0 (fair between strategies) or 50
  /// (as the app syncs normally, to measure what the overlap costs).
  int overlap = 0;

  // What the phone holds and what happened.
  int records = 0;
  int logRows = 0;
  bool busy = false;
  String? status;
  int doneRuns = 0;
  List<SyncResult> results = const [];

  static const networks = ['direct', '4G', '3G', '2G'];

  Future<void> load() async {
    strategy = await engine.strategy();
    network = api.networkProfile ?? 'direct';
    await _counts();
  }

  Future<void> _counts() async {
    records = await runner.recordCount();
    logRows = (await repos.syncLogs.recent()).length;
    notifyListeners();
  }

  Future<void> setStrategy(SyncStrategy s) async {
    strategy = s;
    await engine.setStrategy(s);
    notifyListeners();
  }

  /// Label written to the log and sent as `X-Network-Profile`. The real
  /// delay and bandwidth come from Toxiproxy on the Mac
  /// (experiments/scripts/network_profile.py); this only names them.
  void setNetwork(String n) {
    network = n;
    api.networkProfile = n == 'direct' ? null : n;
    notifyListeners();
  }

  /// Points the app at another server (e.g. Toxiproxy on 10.0.2.2:8666).
  Future<String> setServer(String url) async {
    final clean = await ServerSettings(repos.store).save(url);
    api.baseUrl = clean;
    status = 'Server: $clean';
    notifyListeners();
    return clean;
  }

  Future<void> _busy(String message, Future<void> Function() work) async {
    busy = true;
    status = message;
    notifyListeners();
    try {
      await work();
    } catch (e) {
      status = 'Failed: $e';
    } finally {
      busy = false;
      await _counts();
    }
  }

  Future<void> loadSeed(int count) => _busy('Adding $count records…', () async {
        final made = await SeedLoader(repos).load(count, areaId: areaId);
        status = 'Added $made records. Send them once (baseline) before measuring.';
      });

  /// Empties records, outbox and pull cursor (the sync log stays). Run the
  /// server reset too (server_admin.py reset) so both start equal.
  Future<void> resetPhone() => _busy('Emptying the phone…', () async {
        await repos.store.resetForExperiment();
        status = 'Phone emptied. Results kept.';
      });

  Future<void> runPlan() => _busy('Running…', () async {
        // Automatic sending would add unlabelled syncs between runs.
        if (sync.autoSync) await sync.setAutoSync(false);
        doneRuns = 0;
        results = [];
        final plan = RunPlan(
            experiment: experiment,
            strategy: strategy,
            network: network,
            changedPercent: changedPercent,
            changedCount: changedCount,
            runs: runs,
            overlap: overlap);
        results = await runner.run(plan, onRun: (i, r) {
          doneRuns = i;
          results = [...results, r];
          status = 'Run $i of $runs: ${r.log.durationMs} ms, ${r.log.success ? 'ok' : r.log.errorCode}';
          notifyListeners();
        });
        status = 'Done: ${results.length} runs logged.';
        await sync.refresh();
      });

  void stop() => runner.stop();

  Future<String> saveCsv() async {
    final file = await export.save();
    status = 'Saved $logRows runs to ${file.path}';
    notifyListeners();
    return file.path;
  }

  Future<String> csvText() => repos.syncLogs.toCsv();

  Future<void> clearResults() => _busy('Clearing results…', () async {
        await repos.syncLogs.clear();
        status = 'Results cleared.';
      });
}
