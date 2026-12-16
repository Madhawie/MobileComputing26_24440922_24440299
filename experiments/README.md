# Experiments

Scripts and data for comparing the sync strategies S1 / S2 / S3 (E1–E6).
**Synthetic data only.** Never put real patient data in this folder.

| Folder | Holds |
|---|---|
| `scripts/` | Mock server, experiment runner, data generator, plots |
| `data/` | Raw CSV exported from the app's `sync_log` (one file per experiment) |
| `results/` | Graphs and tables used in the report |

## Running an experiment (E1–E4)

Three parts work together; every sync writes one labelled row to the phone's `sync_log`
(and one to the server's log).

| Where | Tool | Does |
|---|---|---|
| Server | `scripts/server_admin.py` | `reset`, `seed --mothers N`, `stats`, `csv` (server log) |
| Mac | `scripts/network_profile.py` (Toxiproxy) | `setup`, `set 4G/3G/2G/none`, `drops --every 5` |
| Phone | hidden **Tester settings** (long press on the title of the Sync tab) | strategy, network label, server address, add 50/500/1000/5000 records, edit 1/10/50 %, run N times, save CSV |

One measured configuration, for example E1 with 500 records and S2:

1. Server: `python3 experiments/scripts/server_admin.py reset`
2. Mac: `python3 experiments/scripts/network_profile.py set none`; phone tester: network `direct`,
   server `http://10.0.2.2:8666` (emulator through Toxiproxy) or `http://<Mac IP>:8666` (real phone).
3. Phone tester: **Empty phone**, **Add 500**, then **Send now** once on the Sync tab with S3. This is the baseline,
   so the server and phone hold the same records. It isn't one of the measured runs.
4. Mac: `network_profile.py set 4G` (or 3G / 2G for E3); phone tester: the same network label.
5. Phone tester: strategy S2, experiment `E1`, changed **10 records**, runs 5 → **Run test 5 times**.
   Labels look like `E1-n500-k10-S2-4G-o0-r3` (experiment, records, `k10` = 10 records changed or
   `c10` = 10 % changed, strategy, network, pull overlap, run). E1 changes a fixed 10 records at
   50 / 500 / 5,000 so that only the data size varies; E2 and E3 use a percentage of 1,000 records.
6. Repeat 3–5 for S1 and S3 and for 50 / 5000 records.
7. Phone tester: **Save results (CSV)**, then on the Mac:
   `sh experiments/scripts/pull_phone_log.sh e1_data_volume` (debug build), and
   `python3 experiments/scripts/server_admin.py csv --out experiments/data/e1_server_log.csv`.

- **E2** is the same with 1000 records and changed 1 / 10 / 50 %.
- **E4:** run `network_profile.py drops --every 2|5|10 --down 1 --for 120` while the phone runs at 3G. Then compare the phone's log (retries, duplicates) with `server_admin.py stats`: no record should be lost or doubled.
- **E5:** `clinic_simulator.py --pair diff|same|delete` plays both devices, so exactly N records
  conflict: the clinic edits N records, then the PHM pushes stale edits of the same N (a different
  field, the same field, or a delete). Example:
  `python3 experiments/scripts/clinic_simulator.py --pair same --count 50 --strategy S3 --entity growthMeasurement --field weightKg --run-id E5-50-S3-same-r1 --csv experiments/data/e5_pairs.csv`.
  Reset the server and load the same data before every run. The CSV row counts conflicts detected,
  edits kept, flagged overwrites and **silent overwrites** (an edit gone from the record with no
  conflict raised), plus `server_ms`, the server's processing time for the PHM's push (merge time).

Before measuring, turn **Send automatically** off (the tester does it when a run starts), so no unlabelled sync
runs in between. Build the app in profile mode (`flutter run --profile`) for timings; debug builds are slower.
`adb run-as` only reads a debug build's files, so with a profile build use **Copy results (CSV)** on the
tester screen and paste into `experiments/data/<name>.csv` (or pull the file after reinstalling as debug: the
log stays only if the app is not uninstalled).

## Running E1–E3 on one Windows PC

Everything on one machine: the .NET API, SQL Server, Toxiproxy and the Android emulator.
Nothing but Toxiproxy sits between the app and the API, so the timings are clean.
Use the final app (`main` after all PRs are merged). Synthetic data only.

**Once (about 15 min)**

1. Install Toxiproxy: download `toxiproxy-server-windows-amd64.exe` from the Shopify/toxiproxy
   GitHub releases page into a folder of your choice (e.g. `C:\tools`), and start it in its own terminal:
   `C:\tools\toxiproxy-server-windows-amd64.exe` (it listens on port 8474; leave it open).
2. Start the API in Development mode on port 5000 and check `http://localhost:5000/api/health`.
3. From the repo root, put Toxiproxy in front of the API:
   `py experiments\scripts\network_profile.py setup --upstream localhost:5000`
4. Start the app in profile mode (timings; debug builds are slower):
   `cd mobile_app` then `flutter run --profile -d emulator-5554`
5. In the app: sign in as the PHM (`0700000002`, code `000000`, set a PIN). Long-press the
   **Sync** title → Tester settings → Server address `http://10.0.2.2:8666` → **Use this server**.

**One configuration** (example: 500 records, S2). Every configuration starts from the same state:

| Step | Where | Do |
|---|---|---|
| 1 | Terminal | `py experiments\scripts\server_admin.py reset --keep-log` |
| 2 | Terminal | `py experiments\scripts\network_profile.py set none` |
| 3 | Tester | Network **direct** → **Empty phone** → **Add 500** |
| 4 | Sync tab | Strategy **S3**, **Send now** once (baseline, not measured) |
| 5 | Terminal | `py experiments\scripts\network_profile.py set 4G` |
| 6 | Tester | Network **4G**, strategy **S2**, experiment name **E1**, records changed **10 %**, runs **5** → **Run** |

Labels come out as `E1-n500-c10-S2-4G-r1` … `r5`.

**All configurations**

| Exp | Records | Changed | Network | Strategies |
|---|---|---|---|---|
| E1 | 50, 500, 5000 | 10 % | 4G | S1, S2, S3 |
| E2 | 1000 | 1 %, 10 %, 50 % | 4G | S1, S2, S3 |
| E3 | 1000 | 10 % | 4G, 3G, 2G | S1, S2, S3 |

That is 27 configurations × 5 runs. Set the experiment name (E1 / E2 / E3) before each block;
for E3 set the same profile in step 5 and step 6. Do the 5000-record and 2G runs last (slowest).

**Save the results**

1. After each experiment: Tester → **Copy results (CSV)**, paste into Notepad, save as
   `experiments\data\e1_data_volume.csv` (then `e2_amount_changed.csv`, `e3_network.csv`),
   then **Clear results** before the next experiment. The emulator shares its clipboard with Windows.
2. Server log: `py experiments\scripts\server_admin.py csv --out experiments\data\e1_e3_server_log.csv`
3. Write down the PC's CPU, RAM and the emulator image for the report's test bed.
4. Commit the CSVs on a branch (`exp: E1–E3 raw results`) and open a PR; Madhawie runs
   `analyse.py` and writes the results and analysis.

## Summarising the results

`scripts/analyse.py` groups the labelled syncs of one or more CSVs by configuration
(all runs `r1..rN` of the same label) and writes mean / median / p95 sync time and mean bytes:

```bash
python3 experiments/scripts/analyse.py experiments/data/e1_data_volume.csv
python3 experiments/scripts/analyse.py experiments/data/e*.csv --name e1_e3
python3 -m unittest experiments/scripts/test_analyse.py -v
```

- Output: `results/<name>_summary.csv` and `<name>_summary.md` (a table for the report).
- With matplotlib installed (`python3 -m pip install --user matplotlib`) it also draws
  `results/<name>_e1.png` / `_e2.png` / `_e3.png`: sync time (mean ± SD) and data per strategy
  against records, % changed or network.
- Unlabelled syncs (the baseline sync, normal app use) are skipped. Failed runs are counted
  but left out of the timings.
- p95 uses the nearest-rank method, so with 5 runs it is the slowest run.
- Only standard library for the numbers; no pandas needed.

## Checking the real API

`scripts/api_check.py` sends the app's exact JSON to a running API as two devices and prints
PASS / WARN / FAIL per check (see `docs/architecture/connecting.md`):

```bash
python3 experiments/scripts/api_check.py --base http://<windows-pc-ip>:5000
python3 experiments/scripts/api_check.py --base http://localhost:5000 --mock   # against the mock
```

## Mock sync server

A small Python server that follows `docs/architecture/api.md`, so the app can be
tested before the .NET pull endpoint exists. Standard library only.

```bash
python3 experiments/scripts/mock_server.py            # listens on 0.0.0.0:5000
python3 experiments/scripts/mock_server.py --port 5050 --no-auth --delay-ms 200
python3 -m unittest experiments/scripts/test_mock_server.py -v
```

- From the Android emulator the Mac is `http://10.0.2.2:5000`.
- Sign in with the dev staff numbers (`+94700000002` = PHM) and code `000000`.
- `POST /mock/reset` empties the data between runs; `GET /mock/stats` shows counts and conflicts.
- It keeps data in memory only, and is not a replacement for the .NET API in the final results.
