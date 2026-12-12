<p align="center">
  <img src="web/icons/Icon-192.png" width="76" alt="Aervia app icon">
</p>

<h1 align="center">Aervia</h1>

<p align="center">
  A Flutter flight-booking demo for travel across Indonesia<br>
  <a href="#screenshots">Screenshots</a> · <a href="#run-the-demo">Quick start</a> · <a href="docs/ARCHITECTURE.md">Architecture</a> · <a href="docs/FINAL_QA_REPORT.md">QA report</a>
</p>

Aervia takes a traveller from a destination search to a saved itinerary. Try a round trip from Jakarta to Bali, compare cabin fares, choose a seat for each leg, then reopen the ticket after restarting the app. The interface is in Bahasa Indonesia and prices are in Indonesian rupiah.

> **Demo only.** Flight inventory is seeded, bookings and payments are simulated, and e-tickets have no boarding validity. The app collects no card credentials and issues no airline reservations or refunds. Use fictional passenger details.

## Screenshots

These are actual Flutter renders at 390 × 844 logical pixels using local demo data. Select an image to inspect the full capture.

<table>
  <tr><th>Home</th><th>Explore</th><th>Flight search</th></tr>
  <tr>
    <td><a href="docs/screenshots/home.png"><img src="docs/screenshots/home.png" width="260" alt="Jakarta to Bali search with date, passenger and cabin selectors"></a></td>
    <td><a href="docs/screenshots/explore.png"><img src="docs/screenshots/explore.png" width="260" alt="Indonesian destinations with airport codes and starting prices"></a></td>
    <td><a href="docs/screenshots/search.png"><img src="docs/screenshots/search.png" width="260" alt="Departure dates, fare comparisons and flight cards"></a></td>
  </tr>
  <tr><th>Seat selection</th><th>Confirmation</th><th>My Trips</th></tr>
  <tr>
    <td><a href="docs/screenshots/seats.png"><img src="docs/screenshots/seats.png" width="260" alt="Economy cabin showing selected and unavailable seats"></a></td>
    <td><a href="docs/screenshots/confirmation.png"><img src="docs/screenshots/confirmation.png" width="260" alt="Confirmed demo itinerary with outbound and return tabs"></a></td>
    <td><a href="docs/screenshots/trips.png"><img src="docs/screenshots/trips.png" width="260" alt="Upcoming bookings with departure countdowns and ticket actions"></a></td>
  </tr>
</table>

## Features

- **Search and discovery** — Explore eight Indonesian airports, compare nearby dates, filter flights and save a flight with its cabin class.
- **Booking** — Choose one-way or return travel for up to nine passengers. Assign seats and baggage per traveller and flight, then review the itemized total.
- **Checkout** — Simulate a decline, retry, or recover a persisted confirmation after a lost response. View the e-ticket for each passenger and share a concise itinerary.
- **Trip management** — Cancel an upcoming confirmed booking before its first departure. The full itinerary moves to **Dibatalkan**, its seats become available and the original payment stays in history.
- **Accounts and accessibility** — Edit a profile, manage saved travellers, switch appearance and use larger text or reduced motion. Offline demo data stays separate from Supabase accounts.

## Run the demo

The local demo runs without backend credentials. The verified toolchain used Flutter 3.47.6 and Dart 3.13.5. Install Flutter and the SDK for your target platform, then run the following commands.

```sh
git clone https://github.com/ahmadrifai2413-del/Aervia-App.git
cd Aervia-App
flutter pub get
flutter devices
flutter run -d <device-id>
```

Replace `<device-id>` with an ID from `flutter devices`. Android development needs the Android SDK and a device or emulator. iOS requires macOS and Xcode. For a browser-only run, use `flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8080`.

Complete onboarding and choose **Masuk ke demo lokal**. Search **CGK → DPS** within the next four weeks. After confirmation, go to **Perjalanan → Lihat detail → Opsi pembatalan** to try cancelling the trip.

## Technology and architecture

| Layer | Implementation |
| --- | --- |
| Interface | Flutter and Dart, Material components, shared Aviation Blue theme and bundled Plus Jakarta Sans |
| State and routing | Riverpod providers and GoRouter with five persistent navigation branches |
| Local data | Bundled schedule templates, SharedPreferences, secure storage for saved travellers and browser Web Locks for concurrent checkout writes |
| Connected data | Supabase Auth, PostgreSQL, row-level security and transactional database functions |
| Verification | Flutter unit and widget tests, a first-launch journey, isolated PostgreSQL sessions and Chromium checks |

Feature code lives under [lib/features](lib/features). Widgets consume typed state through Riverpod. The [application bootstrap](lib/main.dart) selects local or Supabase repositories at startup. Calendar dates use the airport's local time zone, flight comparisons use UTC instants and prices use whole rupiah.

In connected mode, PostgreSQL locks the booking, verifies ownership, recalculates prices and claims seats atomically. Replaying a payment request returns its stored outcome. Cancellation uses a separate idempotent transaction that releases only the booking's own seats. [Architecture and invariants](docs/ARCHITECTURE.md) · [Migrations](supabase/migrations)

## Optional Supabase setup

Use Docker and the Supabase CLI with an isolated development stack. Run `supabase start` from the repository root. For an existing local stack, apply pending migrations with `supabase migration up --local`. The repeatable [seed](supabase/seed.sql) populates a 28-day schedule.

Copy [config/example.json](config/example.json) to `config/local.json` and set the following values.

| Setting | Development value |
| --- | --- |
| `SUPABASE_URL` | The development project URL. A local stack uses `http://127.0.0.1:54321` on the host or `http://10.0.2.2:54321` from the Android emulator. |
| `SUPABASE_PUBLISHABLE_KEY` | The project's publishable key or legacy public `anon` JWT |
| `AERVIA_GOOGLE_AUTH_ENABLED` | Keep `"false"` until Google and its redirect URLs are configured. |

```sh
flutter run -d <device-id> --dart-define-from-file=config/local.json
```

Flutter build values are visible to clients. Keep privileged database keys, OAuth secrets and SMS credentials on the server. The local configuration file is ignored by Git.

### Development provider checklist

1. In the development project, use Authentication → URL Configuration to allow the exact web URL `http://127.0.0.1:8080/` and `dev.aervia.app://auth/callback`.
2. Under Authentication → Sign In / Providers → Email, enable email signup and **Confirm email**. Use the local mail inbox printed by `supabase status` or configure the development project's SMTP server. Register with an accessible address, open its link in the initiating browser/device, then sign in. Request password recovery and open that link on the same installation. The SDK exchanges the PKCE code and persists the resulting session.
3. In Google Cloud, configure the OAuth consent screen, add development test users, and create a **Web application** OAuth client. Copy the provider callback shown by Supabase (normally `https://<dev-project>.supabase.co/auth/v1/callback`) into the Google client's authorized redirect URIs. Enable **Google** in the development Supabase Auth provider settings and enter the Google client ID and secret there. Only after configuration, set `AERVIA_GOOGLE_AUTH_ENABLED` to `"true"` in the Flutter configuration and rebuild. Android's browsable VIEW filter and iOS's URL scheme accept the app callback above. Google returns to Supabase first. Supabase then redirects to Flutter for the SDK code exchange. [Supabase Google OAuth](https://supabase.com/docs/guides/auth/social-sign-in/auth-google)
4. Choose **Nomor HP** for phone access. The app normalizes Indonesian numbers beginning with `08` to `+62`. Enable **Phone** signups and phone confirmations in Supabase Auth. Select an SMS provider such as Twilio, enter the Account SID, Auth Token and Messaging Service SID in the server's provider settings, and provision a sender authorized for the destination country. Set six-digit OTPs and a resend interval of 60 seconds. Check the provider's trial recipient restrictions and delivery logs with a controlled test phone. [Supabase phone login](https://supabase.com/docs/guides/auth/phone-login)
5. Use two dedicated development identities with separate browser profiles or devices. Confirm A's registration, edit a profile, add a traveller, save a flight and confirm a demo booking. Sign out, restore B and attempt to open A's trip URL. Switch back to A, cancel the booking, reopen the historical ticket, and verify that B can claim the released seat on the same flight. Repeat the Google and SMS sign-in and cold-restart paths with their configured providers.

For a CLI-managed local Auth server, add the following sections to your local Supabase configuration when the credentials are ready. Supply these environment variables to the Supabase CLI process using your development secret store. Restart the local services to reload Auth. Google must accept the exact callback URL advertised by that local Auth server.

```toml
[auth.external.google]
enabled = true
client_id = "env(AERVIA_GOOGLE_CLIENT_ID)"
secret = "env(AERVIA_GOOGLE_CLIENT_SECRET)"

[auth.sms.twilio]
enabled = true
account_sid = "env(AERVIA_TWILIO_ACCOUNT_SID)"
message_service_sid = "env(AERVIA_TWILIO_MESSAGING_SERVICE_SID)"
auth_token = "env(AERVIA_TWILIO_AUTH_TOKEN)"
```

## Tests and QA

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
python -B supabase/tests/verify_local.py
```

The SQL runner creates and removes a temporary loopback-only PostgreSQL cluster. Install PostgreSQL tools and set `PG_BIN` to their directory if needed. The [first-launch test](test/final_journey_test.dart) follows the app through search, checkout, sharing and reopening an itinerary.

| Check | Recorded result |
| --- | --- |
| Flutter | 54 tests passed and static analysis reported no issues |
| PostgreSQL 18 | Seven migrations, repeat seeding, two-owner access checks, competing seat claims, cancellation replay and rollback passed |
| Browser | Chromium at 390 × 844 completed onboarding, demo entry, Profile and reload. Two tabs contending for a cancellation produced one success. |
| Layout | Flutter renderer checks include a 320 × 640 dark layout with 200% text scaling |
| Android | Debug and release APKs built locally |

See the [QA report](docs/FINAL_QA_REPORT.md) for the test environments, fixture boundaries and reproduction steps. Build products and temporary review captures stay local.

## Local mobile preview and final QA

For a release-mode preview in a browser or VS Code mobile preview panel, serve the built bundle on loopback.

```sh
flutter build web --release --no-web-resources-cdn
python -m http.server 8080 --bind 127.0.0.1 --directory build/web
```

Open [the local preview](http://127.0.0.1:8080/) at 390 × 844 or 320 × 640. To regenerate the review captures, run `flutter test --dart-define=AERVIA_CAPTURE_PRODUCT=true`, then `python tool/collect_final_review.py`. The [design studio](docs/DESIGN_SYSTEM.md) runs with `flutter run --debug -t lib/main_design_preview.dart -d <device-id>`.

## Limitations and next steps

- Auth tests use the Supabase SDK with local fixtures. Live email confirmation and recovery, Google OAuth and SMS delivery still need verification with configured providers and two development accounts.
- Native startup and callback handling still need Android and iOS device testing. The iOS build requires a macOS environment. Browser checks used Chromium directly.
- The catalogue covers a limited domestic network. Further work could expand the seeded routes, add translations and support accessible itinerary export.

## Project references

[Product specification](docs/PROJECT_SPEC.md) · [Development history](docs/DEVELOPMENT_PROGRESS.md) · [Design system](docs/DESIGN_SYSTEM.md)

The destination and aircraft illustrations were generated for Aervia. The repository includes [editorial asset provenance](assets/editorial/PROVENANCE.md), [destination art notes](assets/destinations/README.md) and the [SIL Open Font License for Plus Jakarta Sans](assets/fonts/OFL.txt).
