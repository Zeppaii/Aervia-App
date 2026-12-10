# Aervia architecture

## Startup and navigation

`main.dart` initializes Flutter, validates compile-time configuration and builds a Riverpod scope. Empty configuration selects in-memory repositories. An explicitly configured backend initializes the official Supabase client and supplies adapters for Auth and the airport catalogue. SDK initialization failures surface a retry. Configuration errors identify the required correction. Neither failure silently changes backend.

GoRouter owns the entry route and its airport child route. SessionRepository supplies an initial access state and subsequent auth events. Restored and expired sessions therefore use the same guard. Signed-out Supabase users remain on the public entry route. Demo is a separate access state with no backend identity. A new protected feature must extend route protection and database policy together.

## Feature boundaries

| Location | Responsibility |
| --- | --- |
| lib/app | Composition, theme tokens and router lifecycle |
| lib/core/config, lib/core/errors | Environment and shared error presentation |
| lib/features/auth | Access-state contract, repository adapters and injected dependency |
| lib/features/home | Typed Airport, repository interface, offline and Supabase adapters, Riverpod query and catalogue |
| lib/features/splash | Entry screen, wordmark and reduced-motion reveal |
| assets/fonts | Bundled font and license |
| supabase | Local config, ordered migrations, seed and database regression |

Widgets use AsyncValue for loading, resolved data and errors. A successful empty list has its own view. Failed catalogue reads allow explicit retry. User-facing messages omit exceptions, credentials and passenger details. Add feature folders when they acquire code.

## Database ownership

The first migration defines all fifteen requested entities and adds booking_segments. Supabase Auth creates profile identities. Airports, airlines, flights, fares, seat inventory and baggage options are read-only for authenticated clients. Saved flights, travellers and search history are owner-managed. Booking children are readable through the parent booking's owner policy. Direct client writes to bookings, payments, seats and pricing are withheld.

Each booking has one outbound segment and optionally one reversed return segment. Each segment references a fare on its own flight. A passenger belongs to a booking. Composite foreign keys constrain seat and baggage selections to that passenger and segment. Airport zones are IANA identifiers, schedules are timestamptz and prices are whole IDR. Fares and fees are per passenger per segment. Optional seats and baggage are per passenger per segment.

## Atomic confirmation

The second migration exposes confirm_demo_payment. Its security-definer body uses an empty search path, qualifies table names and requires auth.uid() to match the locked booking. It validates itinerary, contact presence, passenger count, cabin, availability and the total from catalogue prices. The caller submits the displayed total for comparison. Discounts are absent from this phase.

A draft progresses through pending_payment to payment_failed or confirmed. Retrying a failed result with a new request ID is supported. Repeating the same request and parameters returns the original outcome. A partial unique index permits one successful payment per booking and one confirmed claim per flight/seat. Row locks in stable flight/seat order serialize competing claims. A failed simulation leaves seats unclaimed. A seat conflict aborts the transaction.

Future draft-editing operations must lock the booking before changing its children and reject edits after submission or confirmation. The app has no draft creation or payment UI in Phase 01. Future work includes a safe availability projection for occupied seats, immutable line-item snapshots for trip receipts, cancellation/release rules and a concurrent multi-session acceptance test. The PRD reserves abandoned and cancelled_demo for later transitions.

## Verification boundary

The Flutter entry-point test uses real router and demo repositories. Session-transition tests inject controllable auth events. SQL tests run against real PostgreSQL with two user identities, owner policies, seed prices and the confirmation function. A full Supabase Auth/PostgREST integration and iOS startup require separate environment checks.
