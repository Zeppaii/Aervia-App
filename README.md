# Aervia

A Flutter flight-booking MVP for Android and iOS. Phase 01 includes a branded entry screen and a small airport catalogue for verifying navigation and data access. The default local demo works offline and requires no account.

## Run locally

Use Flutter stable 3.47.6 with Dart 3.13.5 or a compatible SDK. Run these commands from the repository root.

```sh
flutter pub get
flutter devices
flutter run -d <device-id>
```

The launch screen shows **Demo lokal**. Open **Lihat bandara** to see Jakarta (CGK) and Denpasar (DPS), then use Back to return. The app bundles Plus Jakarta Sans and its license.

Android requires the Android SDK, command-line tools, accepted SDK licenses and a connected device or AVD. iOS requires macOS, Xcode and an iOS simulator or device.

## Optional Supabase development environment

Use a dedicated local development stack with Docker and the Supabase CLI. From this directory, `supabase start` starts the local services. For an existing local Aervia stack, `supabase migration up --local` applies pending migrations. Seed the local database with `supabase/seed.sql` if the stack did not run it on creation. The seed creates two flights departing 7 and 10 days after the initial seed. Reapplying it preserves the original schedules.

Copy `config/example.json` to `config/local.json`. Set `SUPABASE_URL` and the **publishable** client key (`sb_publishable_…`) from your development stack. On an Android emulator, use `http://10.0.2.2:54321` for the host stack. On an iOS simulator, use `http://127.0.0.1:54321`. Use an HTTPS development endpoint when connecting across devices.

```sh
flutter run --dart-define-from-file=config/local.json
```

Compile-time values are visible in a client binary. Keep service-role keys, database credentials and private tokens on the server. The local config is ignored by Git. Two empty values select demo mode. Partial or invalid configuration produces a visible error. In Supabase mode a signed-out user stays on the entry screen until authentication UI ships. A restored session can read seeded airports under RLS.

## Verification

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

The SQL regression in `supabase/tests/confirmation.sql` runs inside a rolled-back transaction. Use an isolated seeded local database with a test administrator and run `psql -X -v ON_ERROR_STOP=1 -f supabase/tests/confirmation.sql` against that database. It exercises the real migration functions and switches to the authenticated role for access tests.

## Project documents

- [Product specification](docs/PROJECT_SPEC.md)
- [Architecture and booking invariants](docs/ARCHITECTURE.md)
- [Phase status and validation](docs/DEVELOPMENT_PROGRESS.md)
- [Contributor instructions](AGENTS.md)
