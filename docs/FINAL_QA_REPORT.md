# Aervia functional MVP · final QA

## Refinement Phase 02 · 12 December 2026

| Check | Evidence |
| --- | --- |
| Development identity | This workspace has the configuration template only. Email confirmation, password reset mail, Google consent and SMS delivery need a configured development project and controlled recipients. The SDK contract tests use a loopback fixture. |
| Profile and data ownership | Disposable PostgreSQL used two separate JWT subject fixtures under the authenticated role. RLS and grants restricted private profile, traveller, saved flight, booking, passenger, receipt and cancellation data. Signup metadata initialized the profile for its user ID. |
| Cancellation and inventory | All versioned migrations applied on a new PostgreSQL 18 cluster. The seed ran twice. Concurrent sessions contended on the same claimed seat, then on the same cancellation. Duplicate requests returned the original timestamp. A second owner successfully claimed the released seat. Retrying the first cancellation left that claim intact. A forced failure when inserting the event rolled back the booking change and both seat releases. |
| Flutter | `dart format lib test` completed. Static analysis found no issues. All 54 Flutter tests passed, including the production-router first-launch booking journey, PKCE exchange and session restore against a fixture, OTP expiry, account changes, cancellation retry, and historical ticket retrieval. |
| Renderer | Ten captured Flutter frames cover confirmation, submission, failure, success and ticket history at 390 × 844 light and 320 × 640 dark with 200% text. The compact sheet scrolls to expose the actions. Open the visual review (local `build/product-review/refinement-phase-02/overview.jpg`). |
| APKs | Both Flutter Android builds completed locally. Debug APK (local `build/app/outputs/flutter-apk/app-debug.apk`) (205,302,252 bytes) and release APK (local `build/app/outputs/flutter-apk/app-release.apk`) (61,492,602 bytes). |
| Preview and browser concurrency | Chromium 160 at 390 × 844 loaded the matching release bundle from http://127.0.0.1:8080/. Onboarding, provider navigation, demo Home, Profile and reload completed without page errors. Two tabs submitted the same one-way offline booking. One succeeded and the second showed the already-cancelled error. Browser storage retained the original payment attempt and a single cancellation timestamp and request ID. The VS Code preview extension itself was not exercised. |
| Native acceptance | ADB listed no device or emulator. Android launch, external browser callback, SMS autofill and cold-session restore need device verification. iOS build and callback acceptance require macOS, Xcode and a simulator or iPhone. |

Run `python -B supabase/tests/verify_local.py` for isolated database verification. Reproduce the functional screenshots with `flutter test --dart-define=AERVIA_CAPTURE_PRODUCT=true test/travel_library_test.dart` followed by `python tool/collect_final_review.py --phase02`. Review provider setup and the two-account acceptance journey in the [development guide](../README.md#development-provider-checklist).

## Prior milestone results

**11 December 2026 · Windows · Flutter 3.47.6 · Dart 3.13.5**

The local demo completes the journey from first launch to a saved, shareable itinerary. The Android artifacts are for local review. Device acceptance, connected-service acceptance and artwork approval remain open.

## Local results and artifacts

| Check | Result |
| --- | --- |
| Flutter formatting and analysis | 69 Dart sources formatted. Final static analysis reported zero issues. |
| Flutter suite | 45 tests passed. Includes email and SMS flows against local fixtures, return services at each additional airport, the continuous first-launch journey, interrupted checkout, per-account offline receipt protection, compact layouts, reduced motion and contrast. |
| Android packages | Debug APK (local `build/app/outputs/flutter-apk/app-debug.apk`) and release-mode APK (local `build/app/outputs/flutter-apk/app-release.apk`). Gradle signs the local release configuration with the development debug key. |
| Web bundle | Local web build (local `build/web/`) and [preview instructions](../README.md#local-mobile-preview-and-final-qa). Material icons are included. The release optimizer also reported an optional CupertinoIcons font reference. The app source uses Material icons. |
| Visuals | 36 final screenshots (local `build/product-review/final/`), including seat selection (local `build/product-review/final/seat-selection.png`), e-ticket (local `build/product-review/final/e-ticket.png`) and compact dark settings (local `build/product-review/final/settings-dark.png`). |

## Verification by surface

| Surface | Exercise | Evidence and boundary |
| --- | --- | --- |
| Flutter product entry | First launch, three onboarding pages, explicit demo admission, flight search, date change, filter, sort, details, fare, passenger, seat, bag, reviewed total, simulated payment, confirmation, share payload, Trips, open detail, restart and reopen the same reference | One continuous test against Bootstrap and the real local booking and payment repositories in `test/final_journey_test.dart`. Restart recreates the app widget and provider tree with retained preferences. Calendar input in this journey uses the product date selector callback. The date picker also has an interaction test. |
| Other itineraries and failures | Round trips, two passengers, per-leg fares and extras, skipped seats, invalid data, occupied seats, duplicate requests, simulated decline, retry, network failure, account cache and lost success response | Booking, flight, payment and travel library tests. The share channel is intercepted to check the actual payload. OS share presentation and OS process termination require a device. |
| PostgreSQL 18 | Six forward migrations, repeat seed, flight, draft, travel-library and confirmation tests, two-connection seat contention | Disposable loopback cluster, stopped after the run. Only one competing transaction confirmed. The losing transaction rolled back. See `build/phase08/sql.log`. |
| Mobile web preview | Release build with local CanvasKit, served on loopback. Headless Chromium at 390 × 844 completed onboarding, entered demo, opened Home and Profile and reloaded with no page errors | Desktop Chromium rendering with mobile dimensions. README describes the same URL workflow for VS Code. The VS Code extension itself and its permission prompts were not exercised. |
| Android | Android SDK 36.0.0 and emulator 37.2.12. ADB executable is present under the SDK's platform-tools | Doctor reports missing cmdline-tools and unknown license status. No authorized physical phone. The existing API 37 AVD started read-only with snapshots disabled and software graphics. WHPX initialized. ADB reported `emulator-5554 offline` before and after reconnect. No usable shell or boot-completion signal was obtained. Diagnosis is limited to that observed failure. |
| iOS | Runner project, plist, redirect, share channel, entitlement and plugin registration inspected | Deployment target 15.0. Runner registers plugins, handles the custom auth URL scheme, uses a scene-aware share sheet with an iPad anchor and declares its app-specific Keychain access group. Compile, signing, callback dispatch, keyboard, share and Keychain behavior require macOS/Xcode and an iOS target. |

## Visual review

Both locally supplied Skyward MP4s were decoded and sampled every two seconds. The first shows the centered wordmark, illustrated login, dotted loading path, Home and ticket-led Trips. The second shows the compact date strip, ticket stack, fare cards, vertical cabin, pinned review/action area, processing and confirmation. The captures support composition and sequence comparisons. Exact easing, frame pacing, gestures and physical-device performance remain unmeasured.

The final screenshot set (local `build/product-review/final/`) contains 36 unmodified Flutter renders. Standard views use 390 × 844 logical pixels. Representative compact views use 320 × 640, with 200% text and simulated safe-area/keyboard insets where applicable. The files use 1.5× capture density. The screenshots come from multiple scenarios with different passengers, dates and fares.

| Reviewed screens | Findings and resulting decisions |
| --- | --- |
| Splash, onboarding, login, registration, recovery | The wordmark stays centered, the flight path remains secondary and the illustrated hero yields to a single form. Reduced motion bypasses the entry delay. Form errors and recovery feedback are exercised with a configured SDK fixture. |
| Home, airport picker, calendar, passenger selector | The search panel remains the first action. Small-screen safe areas, empty airport search and keyboard insets were exercised. Modal selection, cancel and back preserve the parent search. Large text uses scrolling, and navigation gives the active label its own row. |
| Results, date strip, sorting, filters, flight detail | Compared the dark route header, local airport times, horizontal dates and ticket pricing hierarchy with the second recording. Filtering and sorting remain reversible. The compact strip scrolls and the filter sheet still accepts edits with the keyboard shown. |
| Fare, passenger, seat, baggage, review | Fare family and whole-party total stay distinct. The cabin has a center aisle, row labels and icons/text semantics for seat states. A compact user can scroll to the last row, select a seat and reach the sticky action. The reviewed total includes only selected extras. |
| Payment, processing, decline/retry, confirmation, e-ticket | Processing uses the route path. Retry offers an alternative method or a return to review. Confirmation follows persistence. The ticket route identifies cities by airport code and name, and shows the zone alongside each local time. The ticket and receipt retain their demo labels. |
| Trips, trip detail, Explore, Saved, Profile, travellers, settings | Compared ticket hierarchy, countdown and profile initials with the first recording. Trips renders cards on demand and retains category scroll positions. The countdown stops ticking in hidden branches. Checked visible prices against inventory, removal of saved items, passenger selection and persisted appearance. |

Choice chips now use the blue semantic palette in light and dark modes. The dotted path skips a redundant tangent calculation on marker-free frames. Approved future artwork rotates along the path tangent. The browser preview now uses the Aervia app icon, title, description and navy theme color. Its ticket action copies the actual itinerary text. Mobile ticket sharing still uses the operating-system share channel.

### December visual refinement

The 36-frame review includes the Bali dawn artwork from splash to Home, the SMS verification form, revised checkout progress, Saved and Profile. Compare the home screen (local `build/product-review/final/home.png`), SMS challenge (local `build/product-review/final/phone-verification.png`) and profile (local `build/product-review/final/profile.png`). The SMS frame was captured against a test account adapter. The final Flutter capture run passed all 45 tests. Static analysis reported zero issues. The isolated PostgreSQL run exercised the five additional destinations in both directions and cabins. The web release bundle and both Android APKs built locally. On 12 December, Chromium 160 at 390 x 844 exercised onboarding, the SMS method selector, registration navigation, demo entry, Home, Profile and reload. The browser recorded zero page errors. Live email and SMS delivery still require a configured development service.

## Database and privacy

Reviewed the migration chain, grants, owner policies, security-invoker saved-flight view, trusted draft and payment functions, composite keys and unique seat claims. Authenticated clients can read their own booking children and receipts. Client access to a different owner's private rows and unauthorized profile fields is covered by the isolated-role regressions. Draft and confirmation functions lock the owner booking, validate editability, check revision and reconstruct price in integer IDR. Confirmation checks availability and serializes conflicting seat claims. A repeated successful attempt returns its existing receipt. No schema change was needed by this audit.

The client selects its backend through compile-time public configuration. No development config or populated development endpoint/key was available here. Live account registration, PKCE redirects, session restoration, profile and traveller CRUD, search, draft, confirmation, receipt, Trips, saved flight and cross-account RLS checks still need a dedicated development project and two accounts. The official SDK fixtures and PostgreSQL roles exercise different portions of that flow. Browser clipboard and storage permissions are origin-specific.

## Outstanding acceptance items

| Severity | Scope | Required evidence |
| --- | --- | --- |
| High | Native Android | Authorized phone or booted emulator. Install the APK, cold-launch, exercise keyboard, cabin scroll, simulated checkout, native share, restart and secure offline ticket recovery. Profile frame timings against 60 FPS on named hardware. |
| High | Connected Supabase | Dedicated development credentials and two test identities. Verify the complete authenticated lifecycle, two-account isolation and reconnect behavior through Auth and PostgREST. |
| High for iOS | iOS compilation and device | Build and launch with Xcode. Verify signing, callback, Keychain after restart, native share and safe areas on a target device. |
| Medium | Visual sign-off | Obtain the aircraft source, bundling license and approval at phone scale. The dotted FlightPath remains functional. Specifications are in [the design system](DESIGN_SYSTEM.md#aircraft-artwork-awaiting-approval). Compare native motion and scrolling against the recordings. |
| Low | Product and preview | Owner sign-off on provisional Bahasa Indonesia and IDR. Verify the specific VS Code extension's viewport and clipboard policy. Historical Phase 06 receipts can have a total without an itemized breakdown. |

Existing work spanning multiple milestones was already modified or untracked at the beginning of the audit. The last pre-audit commit was `01d9a63`. This audit did not create a mixed-milestone commit.


## Refinement Phase 01 verification · 12 December 2026

| Surface | Refinement result |
| --- | --- |
| Flutter product renderer | 50 tests passed. The 14 entry and Home tests passed again after the welcome composition changed. Five travel library tests passed with explicit assertions for a profile containing two upcoming trips and one completed trip. |
| Visual comparison | 36 baseline and 50 final product frames. Reviewed the five welcome sizes from 320 to 480 logical pixels wide, the aircraft entry and approach, auth states, destination cards, itinerary details, cancellation preview and populated profile. Dark mode, 200% text, simulated keyboard and safe-area insets are represented in the captured scenarios. |
| Web | Release bundle with bundled CanvasKit served at http://127.0.0.1:8080/. Chromium at 390 × 844 exercised Google availability, phone entry, registration, guest access, Home, Profile and reload with zero page errors. |
| Platform acceptance | ADB reported zero attached devices. Native cold startup, physical keyboard presentation and on-device motion timing still require device testing. Live identity-provider configuration and booking cancellation are outside Refinement Phase 01. |

Before (local `build/product-review/refinement-phase-01/before/`) · After (local `build/product-review/refinement-phase-01/after/`) · Browser (local `build/product-review/refinement-phase-01/browser/`) · [Asset provenance](../assets/editorial/PROVENANCE.md)

A cold Chromium launch initially advanced while image decoding was still in progress. The process entry now precaches the aircraft and sky before starting the flight animation. A fresh launch recorded 22 compositor frames. Frames 004 through 018 show the plane entering from the left and moving across the sky as the wordmark appears. The recording ends on onboarding. Cold-start filmstrip (local `build/product-review/refinement-phase-01/browser/verified-film.jpg`)
