import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/sync/sync_strategy.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/widgets.dart';
import 'results_export.dart';
import 'tester_view_model.dart';

/// Hidden tester screen for the experiments (design: Tester settings).
/// Opened by a long press on the Sync tab's title; PHMs never see it.
/// English only on purpose: it is a tool for the project team, not users.
class TesterScreen extends StatefulWidget {
  const TesterScreen({super.key});

  @override
  State<TesterScreen> createState() => _TesterScreenState();
}

class _TesterScreenState extends State<TesterScreen> {
  final _server = TextEditingController();
  final _experiment = TextEditingController(text: 'E1');

  @override
  void initState() {
    super.initState();
    final vm = context.read<TesterViewModel>();
    _server.text = vm.api.baseUrl;
    _experiment.text = vm.experiment;
  }

  @override
  void dispose() {
    _server.dispose();
    _experiment.dispose();
    super.dispose();
  }

  static const _strategyText = {
    'S1': ('Send everything', 'S1 · all records every time'),
    'S2': ('Send changes only', 'S2 · newest upload wins'),
    'S3': ('Send changes safely', 'S3 · versions, clinic edits never lost'),
  };

  Future<bool> _confirm(String title, String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(title)),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<TesterViewModel>();
    final title = Theme.of(context).textTheme.titleMedium;
    final messenger = ScaffoldMessenger.of(context);

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          ScreenHeader(title: 'Tester settings', subtitle: 'Hidden from PHMs · for project tests', onBack: () => context.pop()),
          Expanded(
            child: AbsorbPointer(
              absorbing: vm.busy,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  if (vm.status != null) ...[
                    StatusBanner(kind: StatusKind.good, message: vm.status!),
                    const SizedBox(height: 12),
                  ],
                  Text('How to send records', style: title),
                  const SizedBox(height: 8),
                  for (final s in SyncStrategy.all) _StrategyTile(
                    title: _strategyText[s.name]!.$1,
                    note: _strategyText[s.name]!.$2,
                    selected: vm.strategy.name == s.name,
                    onTap: () => vm.setStrategy(s),
                  ),
                  const SizedBox(height: 12),
                  Text('Network (Toxiproxy profile on the Mac)', style: title),
                  const SizedBox(height: 8),
                  ChoiceToggle<String>(
                    options: [for (final n in TesterViewModel.networks) ChoiceOption(n, n)],
                    selected: vm.network,
                    onChanged: vm.setNetwork,
                  ),
                  const SizedBox(height: 12),
                  LabeledField(label: 'Server address', controller: _server, hint: 'http://10.0.2.2:8666'),
                  const SizedBox(height: 6),
                  SecondaryButton(
                    label: 'Use this server',
                    onPressed: () async {
                      try {
                        _server.text = await vm.setServer(_server.text);
                      } on FormatException catch (e) {
                        messenger.showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    },
                  ),
                  const Divider(height: 32),
                  Text('Data on this phone: ${vm.records} records', style: title),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final n in const [50, 500, 1000, 5000])
                      OutlinedButton(onPressed: () => vm.loadSeed(n), child: Text('Add $n')),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                      onPressed: () async {
                        if (await _confirm('Empty phone', 'Delete every record and change waiting on this phone? '
                            'The results (sync log) stay.')) {
                          await vm.resetPhone();
                        }
                      },
                      child: const Text('Empty phone'),
                    ),
                  ]),
                  const Divider(height: 32),
                  Text('Run', style: title),
                  const SizedBox(height: 8),
                  LabeledField(
                    label: 'Experiment name (start of each run label)',
                    controller: _experiment,
                    onChanged: (v) => vm.experiment = v.trim().isEmpty ? 'E1' : v.trim(),
                  ),
                  const SizedBox(height: 8),
                  const Text('Records changed before each run'),
                  const SizedBox(height: 6),
                  // Positive = percent; negative = a fixed number of records (E1).
                  ChoiceToggle<int>(
                    options: [
                      for (final p in const [1, 10, 50]) ChoiceOption(p, '$p %'),
                      const ChoiceOption(-10, '10 records'),
                    ],
                    selected: vm.changedCount != null ? -vm.changedCount! : vm.changedPercent,
                    onChanged: (v) => setState(() {
                      if (v < 0) {
                        vm.changedCount = -v;
                      } else {
                        vm.changedCount = null;
                        vm.changedPercent = v;
                      }
                    }),
                  ),
                  const SizedBox(height: 8),
                  const Text('Number of runs'),
                  const SizedBox(height: 6),
                  ChoiceToggle<int>(
                    options: [for (final r in const [1, 5, 10]) ChoiceOption(r, '$r')],
                    selected: vm.runs,
                    onChanged: (r) => setState(() => vm.runs = r),
                  ),
                  const SizedBox(height: 8),
                  const Text('Pull overlap (0 = fair comparison, 50 = as the app normally syncs)'),
                  const SizedBox(height: 6),
                  ChoiceToggle<int>(
                    options: const [ChoiceOption(0, '0'), ChoiceOption(50, '50')],
                    selected: vm.overlap,
                    onChanged: (o) => setState(() => vm.overlap = o),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: vm.busy ? 'Run ${vm.doneRuns + 1} of ${vm.runs}…' : 'Run test ${vm.runs} times',
                    loading: vm.busy,
                    onPressed: vm.busy ? null : vm.runPlan,
                  ),
                  for (final r in vm.results.reversed.take(10))
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${r.log.runLabel}: ${r.log.durationMs} ms · ↑${r.log.bytesSent} B ↓${r.log.bytesReceived} B'
                        ' · ${r.log.success ? 'ok' : r.log.errorCode}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  const Divider(height: 32),
                  Text('Results: ${vm.logRows} runs in the sync log', style: title),
                  const SizedBox(height: 8),
                  PrimaryButton(
                    label: 'Save results (CSV)',
                    icon: Icons.save_alt_rounded,
                    onPressed: () async {
                      await vm.saveCsv();
                      messenger.showSnackBar(const SnackBar(content: Text('Saved. Pull it with adb (see below).')));
                    },
                  ),
                  const SizedBox(height: 8),
                  SecondaryButton(
                    label: 'Copy results (CSV)',
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: await vm.csvText()));
                      messenger.showSnackBar(const SnackBar(content: Text('Results copied.')));
                    },
                  ),
                  const SizedBox(height: 8),
                  SelectableText('On the Mac:\n${ResultsExport.adbCommand}', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                    onPressed: () async {
                      if (await _confirm('Clear results', 'Delete all ${vm.logRows} runs from the sync log? '
                          'Save the CSV first.')) {
                        await vm.clearResults();
                      }
                    },
                    child: const Text('Clear results'),
                  ),
                ],
              ),
            ),
          ),
          if (vm.busy)
            Padding(padding: const EdgeInsets.all(12), child: TextButton(onPressed: vm.stop, child: const Text('Stop after this run'))),
        ]),
      ),
    );
  }
}

class _StrategyTile extends StatelessWidget {
  const _StrategyTile({required this.title, required this.note, required this.selected, required this.onTap});
  final String title;
  final String note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? scheme.primaryContainer : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: selected ? scheme.primary : AppColors.border, width: 2),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                    color: selected ? scheme.primary : AppColors.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(note, style: Theme.of(context).textTheme.bodySmall),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
