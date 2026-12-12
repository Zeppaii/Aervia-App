# Development progress

## Delivery plan

The final PRD groups delivery into six stages. This working eight-phase plan splits PRD stage 2 into design system/custom UI components and authentication with screen composition, and stage 4 into passenger/seat selection and review/payment. The split preserves the approved product scope.

| Phase | Work | Status |
| --- | --- | --- |
| 01 Foundation | Flutter shell, navigation, environment, schema and local fixtures | Implemented. Flutter entry, SQL regressions and Android debug build verified. Native startup remains open. |
| 02 Design System & Custom UI Components | Reference-led tokens, motion, inputs, buttons, ticket components and navigation styling | Implemented and verified in the Flutter test renderer. Native-device review pending. |
| 03 Authentication and core screens | Splash, onboarding, email authentication and recovery, session restoration, Home, five tabs and search handoff | Implemented. See Phase 03 verification below. |
| 04 Flight search and results | Date strip, results, sort, filters, flight details and segment selection | Implemented. See Phase 04 verification below. |
| 05 Pre-payment booking | Segment fares, passengers and contact, cabin seats, baggage and draft review | Implemented and verified locally. Device and live integration checks are pending. |
| 06 Review and simulated payment | Payment selection, atomic confirmation and persistent digital ticket | Implemented. See Phase 06 verification below. |
| 07 Travel library | Trips and detail, Explore, saved flights, profile, travellers and appearance | Implemented. Local verification and remaining device checks are recorded below. |
| 08 Polish and QA | Visual audit, booking regression, responsive layouts, email and SMS account entry, regional inventory and release readiness | Local product audit complete. Native and authenticated-service qualification remain open. See the [final QA report](FINAL_QA_REPORT.md). |
| Refinement 01 | Launch aircraft, account entry, editorial destinations, travel tickets, account overview and responsive review | Implemented; verification and acceptance boundaries below. |
| Refinement 02 | Connected authentication, full demo cancellation and regression | Implemented. Disposable PostgreSQL verification passed, including concurrent replay and rollback. External provider and device acceptance pending. |
| Portfolio | English overview, six application captures, setup and verification | Local audit and Flutter regression complete. Provider and native-device acceptance remain open. |

## Verified on 10 December 2026

- Flutter 3.47.6 stable and Dart 3.13.5. The generated project targets Android and iOS. Supabase Flutter 2.18.4, Riverpod 3.5.0 and GoRouter 18.2.0 resolved through Flutter's package solver.
- `flutter pub get` passed. `dart format lib test` formatted the sources. The final formatter check reported 15 files and zero changes. `flutter analyze --no-pub` reported no issues.
- `flutter test --no-pub` passed four tests. The production entry point opened offline, navigated to the CGK/DPS catalogue and returned. Further tests covered configuration validation, misconfiguration UI, protected direct navigation and session changes while a protected screen was open.
- Both SQL migrations applied on a fresh, password-protected PostgreSQL 18 cluster bound to loopback. Minimal auth.users, auth.uid(), anon and authenticated fixtures supplied the Supabase auth contract. Seeding twice produced two airports, one airline, two flights, four fares, 72 seats and four baggage options without duplicates.
- The SQL regression passed for cross-user isolation, direct-write restrictions, a two-person round trip, a server-calculated IDR 4,010,000 total, underpayment rejection, failed/successful replay, per-segment seat claims and rejection of a competing booking. The regression rolled back, and the temporary server stopped.

- The final Android debug build passed with exit code 0. The APK is at `build/app/outputs/flutter-apk/app-debug.apk`. Android and iOS platform metadata, iOS launcher icon sizes, font resources and the archived PRD also passed local file checks.

## Android tooling

The first debug build exposed a Kotlin incremental-cache failure across Windows drives. Flutter plugins live in the Pub cache on C: and this checkout lives on D:. The project disables Kotlin incremental snapshots in android/gradle.properties. Gradle installed NDK 28.2.13676358, Android SDK platforms 35 and 36, and CMake 3.22.1 using previously accepted licenses.

## Open verification

- Android SDK command-line tools are absent and Flutter Doctor could not determine license status. The installed API 37 AVD exited before ADB registration, including a headless software-graphics retry with Windows exit code 0xC0000005.
- iOS native startup requires macOS and Xcode. Live Supabase session restoration and PostgREST access require a configured development stack. SQL verification used real PostgreSQL and a minimal identity fixture.
- The owner will supply the designated Skyward media before Phase 02. Observations from two matching local recordings are logged in PROJECT_SPEC.md.

## Phase 02 verification

The reusable library and debug studio are implemented. See [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) for the component APIs, design tokens, motion and launch command.

- Reviewed the PRD and sampled the two previously identified Skyward clips at two-second intervals. The new components use the observed ticket hierarchy, route treatment and selected navigation treatment. Exact source timings remain unverified.
- Verified the design studio in the Flutter renderer at 390 × 844 in light and dark themes. Inspected the ticket, fare and summary cards, destination, selectors, controls, palette, motion, sheet and confirmation dialog. A second inspection at 320 × 640 with 200% text and reduced motion confirmed the responsive studio header. The capture command writes the review images under build/design-review.
- Final dart format check reported 27 files and zero changes. Flutter analyze reported no issues. All nine Flutter tests passed, including the four foundation regressions and five new design-system tests.
- The API 37 Android emulator remained offline in ADB during the Phase 02 startup check. Native startup and on-device animation performance remain unverified. iOS device verification requires a macOS/Xcode environment.
- Aircraft artwork still needs an approved, licensed asset. FlightPath already accepts the artwork as an aspect-preserving marker. Date-picker localization uses the Flutter SDK localization package already present in the dependency graph.

## Phase 03 verification

- The Dart format check passed across 39 files with zero changes, Flutter analysis reported no issues, and all 14 Flutter tests passed. The Android debug build completed and produced `build/app/outputs/flutter-apk/app-debug.apk`.
- The first launch opens a branded flight-path reveal and three onboarding pages. Finishing or skipping onboarding persists on the device. Returning users proceed to their restored session or the applicable login screen.
- Configured builds use Supabase email/password authentication, email verification, password recovery and sign-out. Offline builds offer a labeled local demo. The official GoTrue client was exercised against a local HTTP fixture for verification-required signup, PKCE email redirects and password sign-in.
- Home uses the seeded airport catalogue and validates its one-way and round-trip forms. Recent searches are stored locally for demo users and in the existing owner-scoped Supabase history table for account users. The five tab branches preserve Home state. The [search route contract](PROJECT_SPEC.md#phase-03-screen-and-route-contracts) defines the handoff for Phase 04.
- Reviewed Flutter renderer captures of the splash, onboarding, login and Home at 390 × 844, and compact dark Home and the airport picker at 320 × 640 with 200% text. The compact test applies safe-area and keyboard insets, scrolls the form and checks the missing-date error. Captures can be regenerated with `flutter test --dart-define=AERVIA_CAPTURE_PRODUCT=true test/widget_test.dart` under `build/product-review/`.
- ADB reported no connected device. Android device startup, native keyboard behavior, on-device animation performance, live Supabase email delivery and OS callback dispatch remain unverified. iOS verification requires macOS and Xcode. Approved aircraft artwork can be added to the existing marker slot.

## Phase 04 verification

- The existing search URL now opens date-based flight results. The date strip, sorting, filters, flight details and itinerary summary use typed schedules and cabin fares. The outbound and return flows validate the route, local flight date and UTC chronology. The edit action returns the selected dates and original party and cabin to Home. See the [flight results specification](PROJECT_SPEC.md#phase-04-flight-results) for pricing and selection rules.
- Compared the results composition with sampled frames from the local Skyward recordings. The implementation uses a dark route header, a horizontal fare calendar and stacked tickets with airline bands and perforated separators. Studio users can open the same interactive results screen from the Kartu tab.
- Applied the three migrations and the seed twice on an isolated PostgreSQL 18 cluster. The resulting catalogue had 322 flights. The authenticated SQL search regression passed for cabin prices, local times across zones, connections, route reversal, date bounds and anonymous access restrictions. The existing confirmation regression also passed. The local database was stopped after verification.
- ADB listed no connected Android device. On-device performance, native keyboard behavior, iOS startup and a search against a configured Supabase project remain pending. The offline app and connected database both serve demonstration schedules.
- All 22 Flutter tests passed. They cover repository date and cabin queries, the official Supabase client against a local PostgREST response fixture, all sort orders and filter categories, timeout recovery, both selection flows, party totals, selection persistence and restoring revised dates to Home. The formatter check reported 46 files and zero changes.
- Reviewed results and details at 390 × 844 in light mode, and date, ticket and filter views at 320 × 640 in dark mode with 200% text. The filter check applies a simulated keyboard inset. Reproduce the captures with `flutter test --dart-define=AERVIA_CAPTURE_PRODUCT=true test/flight_search_test.dart`. The PNGs are written under `build/product-review/`.
- Final Flutter analysis reported no issues. The Android debug build succeeded. The APK at `build/app/outputs/flutter-apk/app-debug.apk` includes all 12 schedule templates.

## Phase 05 verification

- The search selection opens a single Riverpod draft. Fare, passenger, seat, baggage and review screens operate on the same typed itinerary. The [booking specification](PROJECT_SPEC.md#phase-05-booking) and [architecture](ARCHITECTURE.md#pre-payment-draft) describe route guards, optional extras and the Phase 06 handoff.
- Ran all four migrations, the seed twice, and the booking draft, search and confirmation SQL regressions on an isolated PostgreSQL 18 cluster. The draft regression exercised two passengers and two segments, repeat submission, integer repricing, rejection of a blocked occupied seat and cross-owner access restrictions. The cluster was stopped after verification.
- ADB listed no connected Android device. Native-device interaction, iOS builds and an end-to-end session against a configured Supabase project remain pending. The database and SDK adapters are checked locally.
- The formatter checked 54 Dart files with zero changes. Flutter analysis reported no issues and all 28 tests passed. Booking coverage includes the production route from results, return trips with multiple passengers, validation, optional extras, per-segment totals, the Supabase SDK adapter and the review handoff.
- Reviewed renderer captures of the five screens at 390 × 844 and the compact dark passenger form and cabin at 320 × 640 with 200% text. The compact test covers safe areas, a keyboard inset, reduced motion and selecting the last seat row. Regenerate the nine booking PNGs in `build/product-review/` with `flutter test --dart-define=AERVIA_CAPTURE_PRODUCT=true test/booking_test.dart`.
- The Android debug build succeeded and produced `build/app/outputs/flutter-apk/app-debug.apk`.

## Phase 06 verification

- Applied five migrations and the seed twice in a disposable PostgreSQL 18 cluster. The draft, search and confirmation regressions passed, including owner isolation, revision checks, server pricing, duplicate requests, receipt contents and rejected closed bookings. A second connection waited for an uncommitted claim on the same seat. After the winning transaction committed, the other rolled back with zero successful attempts or claims for that booking. The cluster was then stopped.
- The Android debug build produced `build/app/outputs/flutter-apk/app-debug.apk`. ADB reported zero devices. Native share-sheet presentation, device startup, iOS compilation and a session against a configured Supabase project remain unverified.
- All 33 Flutter tests passed, including one-way checkout through the product router, return tickets for multiple travellers, optional extras, recovery from a lost response, persistent local receipts, native share payload and the Supabase SDK adapter against a local HTTP fixture.
- Reviewed seven payment and ticket captures in `build/product-review/`. The method, processing, failure, confirmation and per-passenger ticket screens were rendered at 390 × 844. The dark ticket was rendered at 320 × 640 with 200% text and reduced motion. Reproduce them with `flutter test --dart-define=AERVIA_CAPTURE_PRODUCT=true test/payment_test.dart`.
- Final Flutter analysis reported no issues. The formatter checked 59 Dart files with zero changes.

## Phase 07 verification

- The 39-test Flutter suite passed, including two authenticated SDK identities sharing the same simulated secure store. After the loopback API went offline, only the original account could reopen its history and ticket. The test also covers abrupt HTTP disconnects. Device encryption and persistence across process termination still require native verification.
- The formatter checked 68 Dart files and static analysis reported no issues. The debug studio includes an interactive, labelled trip-card specimen. Historical receipts show their recorded total when an itemized breakdown is unavailable.

- Applied six migrations and the seed twice on an isolated PostgreSQL 18 cluster. The new two-owner regression passed for saved options, traveller CRUD, profile privileges and owner isolation. Confirmation, itemized receipt, rollback and concurrent seat-claim regressions passed. The cluster was stopped afterward.
- Reviewed seven Flutter-rendered product captures under `build/product-review/`. They cover Trips, detail, Explore, saved flights, profile, travellers and dark settings. The compact settings capture uses a 320 × 640 viewport, safe-area insets and 200% text. Reproduce them with `flutter test --dart-define=AERVIA_CAPTURE_PRODUCT=true test/travel_library_test.dart`.
- ADB listed no devices. The Android debug build produced `build/app/outputs/flutter-apk/app-debug.apk`. The checkout and account integration checks use local fixtures.

## Phase 08 backlog

- Obtain owner approval for aircraft artwork and compare the full Trips, cabin, processing and ticket sequences against both Skyward recordings at phone size.
- Review motion timing, scrolling, focus, accessibility announcements, native keyboard and share-sheet behavior on physical devices. Include long names, 200% text, safe areas and reduced motion across the full flow.
- Verify Android cold startup, secure-storage behavior and authenticated offline ticket recovery after process termination. Validate iOS signing, Keychain entitlements, build and launch on macOS with Xcode.
- Run end-to-end sign-in, owner-isolated CRUD, confirmation and reconnect scenarios against a configured Supabase integration environment. Confirm final Bahasa Indonesia copy, IDR and the outstanding PRD acceptance criteria with the owner.

## Phase 08 verification

- Formatted all 69 Dart files. The final `flutter analyze --no-pub` completed with zero issues. The web release bundle was served with its renderer on loopback and the final Chromium session recorded zero page errors.

- Decoded both local Skyward videos and compared sampled frames against the rendered product. Reviewed 35 screenshots in `build/product-review/final/`, including registration, recovery, sorting, calendar and passenger sheets. Checked compact dark layouts, large text, payment retry and the seat map.
- Rechecked the full app-start-to-restart journey through the demo repositories. The complete Flutter suite passed 43 tests, including a checkout closed while a successful operation was in flight. The same persisted receipt reopened once. The suite also exercised marker orientation with reduced motion and selected chip contrast.
- Reapplied six migrations and the seed twice in a disposable PostgreSQL 18 cluster. All isolated SQL suites and the competing seat claim passed. Configuration inspection found no development endpoint or local credentials. Live service qualification remains open.
- Android release and debug builds succeeded locally. The existing read-only API 37 AVD stayed offline through ADB reconnect. iOS plists, entitlements, target 15.0 and native handlers were checked on Windows. Both platforms still require device testing.
- Built Flutter Web and exercised the local preview in headless Chromium at 390 × 844 through onboarding, demo admission, Home, Profile and reload. Browser startup reported no page errors. The README contains the VS Code preview workflow. Asset specifications and remaining acceptance items are in the [final QA report](FINAL_QA_REPORT.md).

## Phase 08 owner-requested refinement · 11 December 2026

Implemented the dawn artwork from launch through Home, gradient checkout headers, flight-path processing, route cards in Saved and an identity card in Profile. Home and Explore offer routes from the expanded catalogue. The email and phone paths share an account repository. A disposable PostgreSQL 18 cluster passed the expanded airport and cabin searches, repeat seed, draft, library, confirmation and competing-seat regressions. [Verification record](FINAL_QA_REPORT.md)

- The final Flutter run passed 45 tests, including the first-launch-to-ticket journey. Static analysis reported zero issues. The capture collector produced 36 product frames. The Android debug and release APKs and the local web bundle built successfully.
- On 12 December, Chromium 160 at 390 x 844 verified onboarding, SMS method selection, registration navigation, demo admission, Home, Profile and reload with zero page errors. Live email and SMS delivery, native app startup and physical-device rendering remain pending.


## Refinement Phase 01 · 12 December 2026

The new launch sequence uses a transparent passenger jet above the horizon. The account welcome gives email, phone, Google availability and registration separate paths, with guest access below. The search panel keeps its existing criteria and now uses quieter selectors, thumbnail route strips and compact recent searches. Eight destination-specific scenes appear as single editorial cards. My Trips uses a paper ticket, status, countdown and visible e-ticket action. Profile shows identity, trip and saved-flight counts, account management and travel support.

The five earlier render comparisons and both original Skyward videos informed the visual review. No account provider or cancellation mutation was added. Connected email and phone still use the existing Supabase repository. Google shows its availability and the cancellation preview leaves the receipt intact. The preview contains simulated inventory and payment.

The full 50-test Flutter suite passed, including first launch through checkout, Trips and receipt reopening. The final welcome pass covers 320 × 640, 360 × 800, 390 × 844, 430 × 932 and 480 × 960. The 320-wide welcome uses dark mode, 200% text and safe-area insets. The suite also covers keyboard insets, long traveller names, reduced motion and compact seat selection. During visual inspection the welcome headline wrapped inside a word at 200%; the final composition uses a shorter headline and reduces the hero height with large text. The 14 entry and Home checks passed again after that change.

Rendered comparisons are under Refinement Phase 01 (local `build/product-review/refinement-phase-01/`). The baseline contains 36 prior renderer frames. The configured account screens use test adapters. The photo-style assets are original generated artwork documented in the [asset inventory](../assets/editorial/PROVENANCE.md). ADB reported zero attached devices; physical Android and iOS startup, keyboard and frame pacing remain pending.

Final visual review covered all 50 refinement renders against the 36 retained baseline frames. The 320-wide, 200% title was adjusted again so its punctuation stays on the same line. A separate 390 × 844 Chromium cold launch verified the precached plane and horizon crossing the actual opening screen. The browser then exercised the account choices, guest Home and Profile with zero page errors. Cold-start evidence (local `build/product-review/refinement-phase-01/browser/verified-film.jpg`)

Static analysis passed with zero issues. The local Android release APK and the web release bundle built successfully. Verified all ten editorial image assets inside the APK. Android on-device and iOS checks remain pending.

## Refinement Phase 02 · 12 December 2026

Implemented SDK-backed authentication and provider availability, OTP normalization and countdown, full-trip cancellation, persistent ticket status, and transaction-safe seat release. On a new PostgreSQL cluster the migrations, repeatable seed, RLS regressions, owner checks, two-connection races and injected-failure rollback passed. The local renderer verified retained payment history, cancelled e-tickets, and both target screen sizes. The [QA report](FINAL_QA_REPORT.md) separates results from external provider and device acceptance.

The final Flutter run passed 54 tests with zero analyzer issues. Ten cancellation-state frames were collected from the Flutter renderer.

Android debug and release APKs and the bundled Flutter Web release built successfully. Chromium verified the loopback preview, reload and two-tab cancellation on the final bundle. Platform-device and live-provider checks remain pending.

## Portfolio preparation

Selected six unmodified Flutter screenshots for the public README. Local review captures, native artifacts, signing files, provider configuration and caches are excluded. The security review covered Git history, staged and working files, document contents, asset metadata and synthetic test identities. The authentication configuration test now constructs unsigned role samples from explicit test data. Flutter analysis and the 54-test suite passed during preparation. Live provider and native-device checks are tracked in the [QA report](FINAL_QA_REPORT.md).
