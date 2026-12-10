# Development progress

## Delivery plan

The final PRD groups delivery into six stages. This working eight-phase plan splits PRD stage 2 into design system/custom UI components and authentication with screen composition, and stage 4 into passenger/seat selection and review/payment. The split preserves the approved product scope.

| Phase | Work | Status |
| --- | --- | --- |
| 01 Foundation | Flutter shell, navigation, environment, schema and local fixtures | Implemented. Flutter entry, SQL regressions and Android debug build verified. Native startup remains open. |
| 02 Design System & Custom UI Components | Reference-led tokens, motion, inputs, buttons, ticket components and navigation styling | Pending |
| 03 Authentication and core screens | Splash/loading, register, login, recovery, session restoration and home/navigation shell | Pending |
| 04 Search and selection | Route, dates, passengers, results, filters, details and fare | Pending |
| 05 Passenger and cabin | Booking drafts, contacts, seat map and baggage | Pending |
| 06 Review and simulated payment | Price review, success/failure, retries and confirmation UI | Pending |
| 07 Persistence and Trips | Saved itinerary, Trips and profile essentials | Pending |
| 08 Polish and QA | Accessibility, performance, responsive layouts and full acceptance checks | Pending |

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
