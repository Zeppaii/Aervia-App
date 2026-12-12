# Aervia development instructions

Read docs/PROJECT_SPEC.md, docs/ARCHITECTURE.md and docs/DEVELOPMENT_PROGRESS.md before changes. The final PRD and the owner's milestone request govern scope. Work on the requested phase only. Update progress after running each relevant check and distinguish implemented, verified and pending work.

## Product and visual requirements

Build the functional mobile MVP with Flutter, Dart, Riverpod, GoRouter and Supabase PostgreSQL. Use seeded inventory, simulated payment and clearly identified demo itineraries. Keep development local. Store releases, production deployments, real reservations, card data and real payment integrations are outside the milestone.

Use the two Skyward references for composition, hierarchy, ticket components and motion. Preserve Aervia branding, Aviation Blue tokens and bundled Plus Jakarta Sans. Use a 4/8 spacing rhythm, legible contrast, scalable text, safe areas, usable tap targets and reduced-motion behavior. Source credible, licensed aircraft and cabin assets, record their provenance and review proportions at phone size. Avoid emoji, crude aircraft geometry, generic template screens and inactive controls that imply a working feature.

## Engineering

- Add features as needed under lib/features. Widgets depend on typed domain data and Riverpod providers. Keep Supabase queries and SDK types behind repository boundaries.
- Keep offline access distinct from an authenticated session. Protect live routes and database rows independently.
- Use integer rupiah, UTC instants and IANA airport time zones. Confirm currency and language before final UI copy.
- Implement draft mutations through trusted routines that lock the parent booking and enforce editable states. Preserve composite keys, RLS and the unique claimed-seat invariant.
- Payment submission requires the signed-in owner, server repricing, an idempotency key and a single transaction. Show confirmation only after the persisted result. Never store raw payment credentials.
- Maintain versioned, forward migrations and repeatable demo seeds. Run database verification only on isolated local data. Keep client keys public in nature and private local configuration out of Git.
- Run pub get after dependency changes, format Dart, run static analysis and tests, and verify startup on supported devices. Report exact blockers and update the phase table. Keep dependencies and code generation minimal.

## Design system

Read docs/DESIGN_SYSTEM.md before UI work. Reuse the components in lib/core/design, use semantic theme roles from lib/app/theme, and keep feature state and price calculation outside presentation components. Pass a meaningful caption to sample tickets. Respect reduced motion, larger text and safe areas. New components should have a working specimen in the debug-only studio and focused interaction tests.

## Final verification

Use the first-launch journey in `test/final_journey_test.dart` for changes crossing search, checkout and Trips. Keep the final screenshot mappings in `tool/collect_final_review.py` aligned with Flutter renderer capture names. Record browser viewport, renderer and native-device results separately in the QA report.

## Identity and cancellation

Use Supabase Auth's PKCE callbacks for connected accounts. Keep provider secrets on the server. Exercise email, Google and phone delivery separately from SDK fixtures. Recheck owner changes before presenting private asynchronous results. Apply cancellation only through the owner-scoped RPC or the serialized local repository. Run the disposable SQL suite including concurrent cancellation, rollback and seat reuse on changes to these paths.
