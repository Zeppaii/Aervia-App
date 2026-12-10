# Aervia product specification

The primary source is the [final PRD v1.0](references/AERVIA_PRD_Final_v1.0.docx), dated 10 December 2026. The Phase 01 brief commissions local project initialization. Aervia is the working name. The end product is a functional demo covering authentication, seeded flight search, fare selection, passengers, optional seats and baggage, review, simulated payment, confirmation and persisted Trips.

## Reference direction

The PRD's first Skyward sequence moves from a dark centered wordmark through illustrated login and flight-path loading to a ticket-led trip view and home search. Its second sequence connects a date strip and stacked flight cards to passenger progress, a vertical cabin map, review, processing and confirmation. Match the framing and motion using original branding and licensed assets. Two local recordings showing Skyward were sampled every four seconds. The owner will supply the designated reference media before Phase 02. The PRD governs Phase 01.

| Local recording | Direct observations |
| --- | --- |
| WhatsApp Video 2026-12-10 at 15.30.30.mp4 | Centered wordmark on a dark gradient, illustrated upper hero above a rounded white login panel, a dotted path over a blurred loading surface, and a persistent bottom navigation bar. |
| WhatsApp Video 2026-12-10 at 15.30.30 (1).mp4 | Dark route header, compact date strip, stacked ticket cards with barcodes, progress steps above passenger and cabin views, a pinned bottom total/action row and a summary card after confirmation. |

Use the PRD for the full screen inventory. Confirm continuity against the owner-supplied media before Phase 02 design review.

## Approved visual decisions

| Token | Value | Role |
| --- | --- | --- |
| Midnight Navy | #10213B | Identity and headers |
| Aviation Blue | #2463D9 | Actions and selections |
| Sky Blue | #83B8F8 | Secondary highlights |
| Soft Blue Surface | #F0F5FC | Content background |
| White | #FFFFFF | Cards and reversed type |

Use Plus Jakarta Sans, 4/8-point spacing, 12–20 px radii, accurate aviation assets, high contrast and reduced motion. PRD semantic colors are success #16845B, warning #A66A00 and error #B42318. This phase uses a wordmark and letterform launcher icon. Detailed motion, cabin graphics and ticket components belong to later phases.

## MVP boundaries and priorities

- P0 includes email/password authentication and recovery, one-way and round-trip search, passenger counts and cabin class, sorting/filtering, airport-local times, fares and benefits, passenger/contact details, optional per-leg seats and baggage, price review, simulated success/failure and retry, persisted confirmation and Trips.
- Home and Trips anchor primary navigation. Explore, Saved, Profile and Settings add P1 discovery, saved options, traveller management and preferences. Social authentication depends on configuration. PDF export is P1. Notifications, multi-city, live tracking and price alerts are deferred.
- The MVP creates an Aervia demo reference. The itinerary has no boarding or ticketing validity. Only the booking owner may access personal data. RLS and the trusted transaction enforce ownership, availability, pricing and idempotency.
- Bahasa Indonesia and IDR are PRD proposals used as working defaults. The foundation limits a booking to nine passengers. Confirm these choices before booking UI and final copy.

The full PRD contains the requirement IDs, acceptance criteria and six delivery stages. The [implementation ledger](DEVELOPMENT_PROGRESS.md) maps them into the eight phases requested for project continuity.
