# Little Bloom – mobile app (Flutter)

Offline-first Android app for mothers, PHMs and the MOH office.
Package name: `little_bloom`. Plan: `docs/architecture/frontend-plan.md`.

Application id `lk.littlebloom.little_bloom`. Languages: English, Sinhala, Tamil.

## Run

```bash
flutter pub get
flutter run        # with an Android emulator running
flutter test
```

### Which server the app talks to

The app looks for the API address in this order:

1. An address saved on the phone (tester screen → server address).
2. `--dart-define=API_BASE_URL=...` at build time.
3. `http://10.0.2.2:5000`: the Mac the emulator runs on.

| Where the API runs | Emulator | Real phone |
|---|---|---|
| Mac (mock server or .NET API) | `http://10.0.2.2:5000` | `http://<Mac IP>:5000`, or `http://127.0.0.1:5000` over USB (below) |
| Partner's Windows PC | `http://<PC IP>:5000` (same Wi-Fi, firewall open) | same |
| Through Toxiproxy on the Mac | `http://10.0.2.2:8666` | `http://<Mac IP>:8666`, or `http://127.0.0.1:8666` over USB |

More detail, including the Windows side: `docs/architecture/connecting.md`.

### On a real Android phone

```bash
flutter devices                                   # note the phone's id
flutter run -d <phone id> --dart-define=API_BASE_URL=http://<Mac IP>:5000
```

- Turn on Developer options → USB debugging (Xiaomi: also **Install via USB**, and tap the
  install prompt on the phone).
- Some Wi-Fi networks (campus, public) stop devices from reaching each other. Then connect over
  USB and forward the ports; redo this after every reconnect:

  ```bash
  adb reverse tcp:5000 tcp:5000
  adb reverse tcp:8666 tcp:8666
  flutter run -d <phone id> --dart-define=API_BASE_URL=http://127.0.0.1:5000
  ```

- For timings use a profile build: `flutter run --profile -d <phone id> ...`. Debug builds are
  much slower and would distort the experiments.

### Signing in (development data only)

Staff sign in with a phone number and a one-time code. On the mock server and on the .NET API
in Development mode the code is always `000000`; `+94700000002` is the dev PHM. All people and
records are synthetic; never enter real patient data.

A mother can sign in once a PHM has added her and her record has synced: the server (mock and
.NET) then makes her account from her phone number. To try it, as the PHM add a mother with a test
number such as `0700000101`, tap **Send now**, sign out (icon on Today), choose *I'm a mother*
and use that number with code `000000`. She sees only her own records and cannot change them.

### Tester screen (experiments)

Long-press the **Sync** title on the PHM Sync tab. It adds synthetic records, edits a chosen
percentage, runs S1 / S2 / S3 N times with a label such as `E1-n500-c10-S2-4G-o0-r1`, and saves
the sync log as CSV. The full procedure is in `experiments/README.md`.

### Release APK

```bash
flutter build apk --release --dart-define=API_BASE_URL=http://<server>:5000
# → build/app/outputs/flutter-apk/app-release.apk (about 57 MB: all CPU types)
```

`--split-per-abi` makes one smaller APK per CPU type; modern phones need `app-arm64-v8a-release.apk` (about 20 MB).

The release build is signed with the debug key: fine for the demo and for installing on a
test phone, not for Google Play.

## Tests

```bash
flutter test                     # all
flutter test test/unit           # models, outbox, sync strategies, pull/push, token refresh
flutter test test/widget         # screens, sign-in flow, languages
```

`test/helpers/` holds fakes (sync server, auth API, connectivity) so the tests need no network.

## Folder structure (MVVM + Repository)

```
lib/
  main.dart                 entry point
  app/                      root widget, router, providers
  core/
    constants/              base URL, app-wide values
    network/                API client (counts bytes sent/received)
    storage/                sqflite database helper and schema
    sync/                   sync engine, strategies S1 / S2 / S3, outbox
    theme/                  colours and fonts
  data/
    models/                 Mother, MaternalVisit, Child, GrowthMeasurement, ...
    repositories/           read/write SQLite, write outbox on every change
  features/
    common/                 splash, sign-in, settings, help, notifications
    parent/                 mother screens (home, growth, vaccines, advice, ...)
    phm/                    midwife screens (register, growth record, sync, ...)
    moh/                    MOH office screens (dashboard, reports, staff, ...)
  shared/widgets/           reusable widgets
  l10n/                     English, Sinhala, Tamil strings
test/unit/                  unit tests (models, outbox, sync)
```

Flow: Screen (View) → ViewModel (Provider) → Repository → SQLite ↔ Sync service ↔ REST API.
