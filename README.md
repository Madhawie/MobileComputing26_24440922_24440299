# Little Bloom

An offline-first Android app for maternal and child health records in Sri Lanka, and an experiment
that compares three ways to synchronise those records.

MCS4302 Mobile Computing, group project.

**All people and records in this repository are synthetic. Never enter real patient data.**

## The problem

Public Health Midwives (PHMs) record pregnancy visits, growth and vaccines during home visits, often
with weak or no signal. Clinic staff may change the same record at the same time. If the last upload
simply wins, one of the two edits disappears and nobody is told.

The app therefore saves every change on the phone first and syncs later. We measured which sync
strategy keeps the records correct, and what it costs in time and data.

## Three sync strategies

| | S1 Full (baseline) | S2 Delta | S3 Versioned delta (proposed) |
|---|---|---|---|
| Sends | Every record | Changed records | Same as S2 |
| Receives | Every record | Changes since the last sync | Same as S2 |
| Conflict rule | Last upload wins | Last upload wins | Server compares versions and fields |
| Two edits clash | One edit silently lost | One edit silently lost | Merged, or flagged for a person to check |

With every strategy, a change waits in an outbox until the server confirms it. Each change has a unique
`operation_id`, so sending it again never saves it twice.

## Results

| Measure | S1 | S2 | S3 |
|---|---|---|---|
| Data per sync (1,000 records, 10 % changed) | 983 KB | 104 KB | 104 KB |
| Sync time on emulated 2G (same data) | 52.6 s | 7.1 s | 6.9 s |
| Sync time with 5,000 records on emulated 4G | timed out | 5.0 s | 6.3 s |
| Recovery with a cut every 2 s (emulated 3G) | 192.6 s | 5.5 s | 5.4 s |
| Changes lost or duplicated in 27 interrupted runs | 0 | 0 | 0 |
| Silent overwrites in 100 conflicts | 100 | 100 | 0 |

Times are medians of 5 runs (3 runs for the connection cuts). Only S3 protects concurrent edits. It sends
the same data as S2 and took 28 % longer for 500 changes, because the server compares versions.

Limits: emulated networks, one Android emulator, the server on the same PC, synthetic data and a small
number of runs.

Raw data: [`experiments/data/`](experiments/data/) with [run notes](experiments/data/RUN_NOTES.md).
Graphs and tables for E1 to E3: [`experiments/results/`](experiments/results/).

## The app

One app with three roles, in English, Sinhala and Tamil:

- **PHM:** registers mothers and children, records visits, growth and vaccines offline, checks conflicts.
- **Mother:** reads her own children's growth chart, vaccines and advice.
- **MOH office:** sees the area overview and reports. The admin also manages staff accounts.

## Architecture

```
Phone:   Screen -> ViewModel -> Repository -> SQLite (records + outbox)
                                                |
                                           Sync engine (S1 / S2 / S3)
                                                |  REST + JWT
Server:                            ASP.NET Core API -> SQL Server (records, history, operation ids)
```

| Part | Technology | Folder |
|---|---|---|
| Mobile app | Flutter, Provider, SQLite | [`mobile_app/`](mobile_app/README.md) |
| Backend API | ASP.NET Core (.NET 10), EF Core, SQL Server | [`backend/`](backend/README.md) |
| Experiments | Python 3, Toxiproxy, matplotlib | [`experiments/`](experiments/README.md) |
| Documents | Requirements, screen designs, [sync contract](docs/architecture/api.md) | `docs/` |

## Run it

You need the .NET 10 SDK, SQL Server (Express is enough), Flutter and an Android emulator.

**1. Server** (Windows). First check the SQL Server name in `backend/src/LittleBloom.Api/appsettings.json`.

```bash
dotnet tool install --global dotnet-ef
cd backend
dotnet ef database update -p src/LittleBloom.Infrastructure -s src/LittleBloom.Api
dotnet run --project src/LittleBloom.Api --launch-profile http
```

**2. App**, with the emulator running on the same computer.

```bash
cd mobile_app
flutter pub get
flutter run
```

Sign in as a midwife with `+94700000002` and the code `000000`. This code works only in Development mode.

- Server on another computer, or a real phone: [connecting.md](docs/architecture/connecting.md).
- No SQL Server: use the [mock server](experiments/README.md#mock-sync-server) instead.

## Tests

```bash
cd mobile_app && flutter test
cd backend && dotnet test
cd experiments/scripts && python3 -m unittest
```

Run each line from the root folder. The backend's database tests need SQL Server LocalDB (Windows); set
`LITTLEBLOOM_SKIP_DB_TESTS=1` to skip them.

To repeat the experiments, see [`experiments/README.md`](experiments/README.md).

## Team

| Member | Main work |
|---|---|
| [@Madhawie](https://github.com/Madhawie) | Flutter app, client side of sync, experiments E1 to E3 |
| [@MaleeshaGunarathna](https://github.com/MaleeshaGunarathna) | .NET API, database, conflict resolver, experiments E4 and E5 |

The final version for assessment is tagged `v1.0-final`.
