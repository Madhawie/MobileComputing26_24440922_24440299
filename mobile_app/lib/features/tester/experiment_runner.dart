import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import '../../core/storage/schema.dart';
import '../../core/sync/sync_engine.dart';
import '../../core/sync/sync_strategy.dart';
import '../../data/models/models.dart';
import '../../data/repositories/app_repositories.dart';

/// What one experiment run is: E1–E6 with its settings.
class RunPlan {
  const RunPlan({
    required this.experiment,
    required this.strategy,
    required this.network,
    required this.changedPercent,
    required this.runs,
    this.overlap = 0,
    this.changedCount,
  });

  /// `E1`, `E2` …: the first part of every run label.
  final String experiment;
  final SyncStrategy strategy;

  /// `4G`, `3G`, `2G` or `direct`: which Toxiproxy profile is on.
  final String network;

  /// Share of the phone's records edited before each run (1, 10, 50).
  /// Ignored when [changedCount] is set.
  final int changedPercent;

  /// A fixed number of records edited before each run, whatever the total
  /// (E1: 10 changes at 50, 500 and 5,000 records, so only the data size
  /// varies). Null: edit [changedPercent] % instead.
  final int? changedCount;
  final int runs;

  /// Pull overlap for these runs (0 = only what is new; the app uses 50).
  final int overlap;

  /// `E2-n1000-c10-S3-3G-o0-r4`: everything needed to group runs in pandas.
  /// `c10` = 10 % changed; `k10` = 10 records changed ([changedCount]).
  String label(int records, int run) =>
      '$experiment-n$records-${changedCount != null ? 'k$changedCount' : 'c$changedPercent'}'
      '-${strategy.name}-$network-o$overlap-r$run';
}

/// Runs an experiment on the phone: before each run, edit [RunPlan.changedPercent]
/// of the records (like a PHM's day of work, through the normal repositories,
/// so every edit is in the outbox), then sync once with the chosen strategy.
/// Each sync writes its own labelled `sync_log` row (SyncEngine).
class ExperimentRunner {
  ExperimentRunner(this.repos, this.engine, {this.seed = 7});

  final AppRepositories repos;
  final SyncEngine engine;
  final int seed;
  bool _stop = false;

  /// Asks a running [run] to stop after the current sync.
  void stop() => _stop = true;

  /// Records on the phone that are not deleted (the "n" of the label).
  Future<int> recordCount() async {
    var n = 0;
    for (final t in Tables.byEntity.values) {
      n += Sqflite.firstIntValue(await repos.store.db.rawQuery('SELECT COUNT(*) FROM $t WHERE deleted = 0')) ?? 0;
    }
    return n;
  }

  /// Edits [percent] % of all records (at least 1 if there are any). The
  /// same run number picks the same records, so S1, S2 and S3 runs change
  /// the same data. Returns how many records were edited.
  Future<int> editPercent(int percent, String tag, {int run = 1}) async {
    final ids = await _shuffledIds(run);
    if (ids.isEmpty) return 0;
    return _editFirst(ids, math.max(1, (ids.length * percent / 100).round()), tag);
  }

  /// Edits exactly [count] records (or all, if there are fewer). Same run
  /// number, same records, as [editPercent].
  Future<int> editCount(int count, String tag, {int run = 1}) async {
    final ids = await _shuffledIds(run);
    return _editFirst(ids, math.min(count, ids.length), tag);
  }

  Future<int> _editFirst(List<(String, String)> ids, int count, String tag) async {
    for (final (entity, id) in ids.take(count)) {
      await _edit(entity, id, tag);
    }
    return count;
  }

  /// Every record that is not deleted, in an order fixed by [seed] and [run].
  Future<List<(String, String)>> _shuffledIds(int run) async {
    final ids = <(String, String)>[];
    for (final MapEntry(key: entity, value: table) in Tables.byEntity.entries) {
      for (final row in await repos.store.db.query(table, columns: ['id'], where: 'deleted = 0', orderBy: 'id')) {
        ids.add((entity, row['id'] as String));
      }
    }
    ids.shuffle(math.Random(seed * 1000 + run));
    return ids;
  }

  /// One small change per record type, in a field the PHM really edits.
  Future<void> _edit(String entity, String id, String tag) async {
    final row = (await repos.store.db.query(Tables.byEntity[entity]!, where: 'id = ?', whereArgs: [id])).single;
    final m = Map<String, dynamic>.of(row);
    switch (entity) {
      case Mother.entityName:
        await repos.mothers.update(Mother.fromMap(m..['address'] = 'Edited $tag'));
      case MaternalVisit.entityName:
        await repos.visits.update(MaternalVisit.fromMap(m..['notes'] = 'Edited $tag'));
      case Child.entityName:
        await repos.children.update(Child.fromMap(m..['born_at'] = 'Edited $tag'));
      case GrowthMeasurement.entityName:
        await repos.growth.update(GrowthMeasurement.fromMap(m..['notes'] = 'Edited $tag'));
      case Vaccination.entityName:
        await repos.vaccinations.update(Vaccination.fromMap(m..['batch_no'] = 'E-$tag'));
    }
  }

  /// Runs the plan. [onRun] is told after every sync (for the progress
  /// bar). Stops early when [stop] is called.
  Future<List<SyncResult>> run(RunPlan plan, {void Function(int run, SyncResult result)? onRun}) async {
    _stop = false;
    final results = <SyncResult>[];
    final appOverlap = engine.overlap;
    engine.overlap = plan.overlap;
    try {
      for (var i = 1; i <= plan.runs && !_stop; i++) {
        final n = await recordCount();
        final label = plan.label(n, i);
        if (plan.changedCount != null) {
          await editCount(plan.changedCount!, label, run: i);
        } else {
          await editPercent(plan.changedPercent, label, run: i);
        }
        SyncResult? result;
        // Auto-sync may be running; wait for it rather than skip the run.
        while ((result = await engine.syncNow(strategy: plan.strategy, runLabel: label)) == null) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        results.add(result!);
        onRun?.call(i, result);
      }
    } finally {
      engine.overlap = appOverlap; // normal syncs keep the safety overlap
    }
    return results;
  }
}
