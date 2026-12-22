# E1–E5 run notes (18–19 Dec 2026)

Raw results for experiments E1–E5, run on Maleesha's PC following Madhawie's brief
(`maleesha_claude_brief.md` + the update after the slide feedback). Synthetic data only.
Networks are **emulated** with Toxiproxy (latency, jitter and bandwidth; profiles from
`experiments/scripts/network_profile.py`).

## Test bed

| Item | Value |
|---|---|
| PC | Intel Core i5-10210U @ 1.60 GHz (4 cores / 8 threads), 7.9 GB RAM |
| OS | Windows 11, build 10.0.26300 |
| Server | ASP.NET Core .NET 10 API (Development, port 5000) + SQL Server Express (`SQLEXPRESS02`), same PC |
| Phone | Android emulator `Lab01_Pixel`, Android 16 (API 36) Google APIs x86_64, 4 vCPU, 2 GB RAM, software GPU (`-gpu swiftshader_indirect`) |
| App build | Flutter **profile** build (`flutter drive --profile`) |
| Network emulation | Toxiproxy 2.13.0 between the emulator (10.0.2.2:8666) and the API; 4G 50±10 ms / 1500 KB/s, 3G 200±50 ms / 200 KB/s, 2G 650±150 ms / 30 KB/s, both directions |
| Python | 3.12.10 (E5 scripts) |

## How the runs were made

- **E1–E3** and **E4**: `mobile_app/integration_test/experiments_test.dart`, run with
  `flutter drive --profile`. It calls the same code as the hidden Tester screen
  (`SeedLoader`, `ExperimentRunner`, `SyncEngine`) instead of tapping its buttons, and follows the
  brief's steps for every setting: server reset (`keepSyncLog`), network none, empty phone, add N,
  one S3 baseline sync (label `baseline-…`, not measured), set the network, 5 measured runs.
  Labels follow `experiments/README.md` (`E1-n500-c10-S2-4G-o0-r3`).
- **E5**: `experiments/scripts/clinic_simulator.py --pair diff|same`, 10/50/100 edits × S1/S2/S3 ×
  5 runs, server reset and `seed --mothers 60` before every run,
  `--entity growthMeasurement --field weightKg` (different fields) or `--field notes` (same field),
  `--csv experiments/data/e5_clinic.csv --run-id E5-<n>-<S>-<diff|same>-r<n>`.
- Definitions as in the brief: sync time = start of push to end of pull; bytes = HTTP request +
  response bodies as built by the app; success = every outbox row acknowledged; retry = a batch
  resent after a drop, timeout or 5xx.

## Files

| File | What |
|---|---|
| `e1_data_volume.csv`, `e2_amount_changed.csv`, `e3_network.csv` | Phone sync log rows of the measured runs (format of the Tester's "Copy results (CSV)"), input for `analyse.py` |
| `e4_connection_drops.csv` | One row per E4 run: cuts, syncs, failed syncs, retries, recovery time, outbox left, operations and history rows saved on the server, duplicates, lost updates |
| `e4_sync_attempts.csv` | Every sync attempt during E4 (label `…-r<n>-a<k>`) |
| `e5_clinic.csv` | One row per E5 run from `clinic_simulator.py` |
| `e1_e4_phone_sync_log_all.csv` | All phone sync log rows, baselines included |
| `e1_e5_server_log.csv` | Server sync log (`server_admin.py csv`) |
| `run_notes_generated.md` | Settings, failures and re-runs as printed by the runner |

## Failed runs, re-runs and deviations (kept, not dropped)

1. **First E1–E3 pass:** 17 of 27 settings ran. The other 10 failed *before measuring*: the server
   reset timed out after 30 s, because `RecordHistory` grew to millions of rows (S1 writes a history
   row for every record it sends). Fixed in `ExperimentService.ResetAsync` (10-minute command
   timeout) and the 10 settings were re-run with the same procedure:
   E2 c1/c10/c50 S2, E3 4G S2, E3 3G S2, E1 n5000 S2 and S3, E3 2G S1/S2/S3.
2. **E1, 5,000 records, S1, 4G: all 5 runs failed** with `TIMEOUT` after about 210–310 s each,
   each trying to move about 2.5 MB up and 0.7 MB down. This is a result (full sync does not finish
   at this size on this test bed), not a setup fault; the rows are in `e1_data_volume.csv` with
   `success = 0`.
3. **First E4 pass:** all 27 runs failed before measuring (same reset timeout). A second pass was
   stopped by us after 2 runs (evening of 18 Dec). E4 was then run completely on 19 Dec; only that
   complete run is in `e4_connection_drops.csv`.
4. **E4 runs per setting: 3 instead of 5.** Each run includes 120 s of cuts; 5 runs would have
   added about an hour of laptop time.
5. **E4 procedure:** 1,000 records, 10 % changed, emulated 3G. Cuts of 1 s every 10, 5 or 2 s for
   120 s (`--down 1 --for 120`, same as `network_profile.py drops`) while the phone keeps syncing;
   after the cuts, plain 3G and sync until the outbox is empty. Recovery time = start of the first
   sync to an empty outbox. Duplicates = history rows saved minus processed operations (a change
   saved twice adds a history row without a new operation). Lost updates = edited values on the
   phone that a fresh pull on a second device does not show.
   S1 re-sends every record on each attempt, so its operations/history counts are multiples of
   1,000; that is S1's normal behaviour, not duplicates.
6. **E5 used `--pair` mode** (the simulator plays both the PHM phone and the clinic), so exactly
   10/50/100 records clash and silent losses are counted by the script. Madhawie was not reachable;
   the phone + simulator version will only be recorded for the demo video. In `--pair diff` with the
   clinic on `weightKg`, the PHM side edits `heightCm` (the script's choice), not `notes`.
7. **Sign-in limit:** the API normally allows 5 sign-in codes per phone in 10 minutes; for the runs it
   was started with `Auth__MaxOtpRequestsPer10Min=100000` because the scripts sign in hundreds of times.
8. **Emulator:** crashed once on the hardware GPU ("Failed to find ColorBuffer"); all measured runs
   used the software GPU.
9. **Test suites before measuring:** backend 49 passed / 3 failed (the integration tests hit the
   sign-in limit; fixed in `DbApiFactory`); app 261 passed / 3 failed (widget timing checks on this
   slow PC) and then hung on "database locked", so that run was stopped.

10. **E5 delete vs update (added 22 Dec 2026, asked for by Madhawie):** `clinic_simulator.py --pair delete`,
    10/50/100 × S1/S2/S3 × 5 runs = 45 runs, same procedure as the other E5 runs (server reset and
    `seed --mothers 60` before every run, `--entity growthMeasurement --field weightKg`, run ids
    `E5-<n>-<S>-delete-r<n>`, appended to `e5_clinic.csv`). API only (no phone), API started with the same
    raised sign-in limit. No failed runs.

## Quick look (medians; Madhawie's `analyse.py` gives the full tables and graphs)

- E1 (4G, 10 % changed): 500 records S1 9.1 s / 492 KB, S2 0.9 s / 53 KB, S3 1.0 s / 53 KB;
  5,000 records S2 5.0 s and S3 6.3 s / 515 KB, S1 failed.
- E3 (1,000 records, 10 %): 2G S1 52.6 s / 983 KB vs S2 7.1 s and S3 6.9 s / 104 KB.
- E4: 0 duplicates and 0 lost updates in all 27 runs; every outbox emptied. Cuts every 2 s:
  S1 recovery about 190 s (4–5 failed attempts, 25 retries), S2/S3 5–14 s.
- E5: S1 and S2 lost every conflicting edit silently (10/50/100 of 10/50/100); S3 detected every
  conflict and lost none (different fields merged, same field flagged with the old value kept).
- E5 delete vs update: S1 and S2 lost the clinic's update silently in every run (the delete won;
  10/50/100 of 10/50/100); S3 kept the clinic's update and flagged the delete in every run, 0 silent.
  Server time per run about 0.1–0.2 s for 10 edits and 0.6–0.9 s for 100.
