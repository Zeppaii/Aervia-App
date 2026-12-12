# Aervia architecture

## Startup and navigation

The process entry precaches the aircraft cutout and its sky in Flutter’s image cache before the splash timeline begins. The launch wordmark covers that short decode window. Reduced motion bypasses the artwork preparation and the animated hold. Bootstrap still creates the existing repositories and the router chooses onboarding, account entry or the restored session.

`main.dart` initializes Flutter, validates compile-time configuration and builds a Riverpod scope. Empty configuration selects in-memory repositories. An explicitly configured backend initializes the official Supabase client and supplies adapters for Auth and the airport catalogue. SDK initialization failures surface a retry. Configuration errors identify the required correction. Neither failure silently changes backend.

GoRouter observes EntryState for splash completion, the on-device onboarding preference and auth events. First-run completion persists via shared_preferences. Demo admission is an explicit in-memory choice. Supabase mode delegates login, registration, sign-out, session restoration and recovery to the official client through AccountRepository. A password-recovery event opens the reset screen. Normal navigation is guarded independently of database RLS.

A StatefulShellRoute preserves the five tab branches and the home draft. The search route encodes calendar dates, airport codes, passenger count and cabin into its URI. SearchCriteria validates both submissions and incoming result URLs. The local demo keeps four recent criteria on device. Connected accounts write to search_history and retrieve their latest distinct future searches using their authenticated ID.

## Feature boundaries

| Location | Responsibility |
| --- | --- |
| lib/app | Composition, theme tokens and router lifecycle |
| lib/core/config, lib/core/errors | Environment and shared error presentation |
| lib/core/design | Shared presentation components and motion. Features supply localized data and callbacks. |
| lib/features/design_preview | Interactive development specimens, launched through lib/main_design_preview.dart. |
| lib/features/auth | Access-state contract, repository adapters and injected dependency |
| lib/features/home | Typed Airport, repository interface, offline and Supabase adapters, Riverpod query and catalogue |
| lib/features/splash | Entry screen, wordmark and reduced-motion reveal |
| assets/fonts | Bundled font and license |
| supabase | Local config, ordered migrations, seed and database regression |

Widgets use AsyncValue for loading, resolved data and errors. A successful empty list has its own view. Failed catalogue reads allow explicit retry. User-facing messages omit exceptions, credentials and passenger details. Add feature folders when they acquire code.

## Database ownership

`FlightRepository.search` takes two airport codes, a cabin and an inclusive window of up to seven origin-local dates. The offline implementation expands the bundled schedule templates. The connected implementation calls the authenticated, security-invoker `search_demo_flights` SQL function. It joins the existing airports, airlines, flights and fare options under their catalogue policies. The database computes local wall times using each airport's IANA zone and returns UTC instants for chronological comparisons. Unscheduled flights, past departures and flights without a matching cabin fare are omitted. Search results represent demo schedules and starting prices. Seat claims and final repricing remain booking responsibilities.

Riverpod shares each date window across the date strip, results, filters and details. Repository failures expose a retry and the twelve-second deadline exposes a timeout. Sorts and filters operate on the retrieved window in memory. Flight selection and draft filters stay in the results screen while the user opens or dismisses sheets. The two cabin fare lists in the demo and SQL adapters are ordered from lowest total price first.

The first migration defines all fifteen requested entities and adds booking_segments. Supabase Auth creates profile identities. Airports, airlines, flights, fares, seat inventory and baggage options are read-only for authenticated clients. Saved flights, travellers and search history are owner-managed. Booking children are readable through the parent booking's owner policy. Direct client writes to bookings, payments, seats and pricing are withheld.

Each booking has one outbound segment and optionally one reversed return segment. Each segment references a fare on its own flight. A passenger belongs to a booking. Composite foreign keys constrain seat and baggage selections to that passenger and segment. Airport zones are IANA identifiers, schedules are timestamptz and prices are whole IDR. Fares and fees are per passenger per segment. Optional seats and baggage are per passenger per segment.

## Atomic confirmation

### Pre-payment draft

`bookingProvider` owns one typed `BookingDraft` for the current app session. Selecting another itinerary reconciles segments by flight ID and cabin, refreshes the catalogue, and preserves compatible fares, seats, baggage, passengers and contacts. A change of account or exit from the local demo clears the provider. Personal fields stay out of route URLs, local preferences and application logging.

`/booking/fare`, `/booking/passengers`, `/booking/seats`, `/booking/baggage` and `/booking/review` represent the ordered flow. The controller validates transitions. GoRouter redirects an out-of-order request to the current step. A missing draft offers a new search. Back navigation returns to the preceding step. Steps before review live in memory.

`BookingRepository` reads segment fares, cabin inventory, baggage and saved travellers. The connected adapter obtains the actual base and fee components from fare_options. The authenticated `booking_cabin` function projects seat number, price, blocked state and occupancy. It combines demo occupancy with actual claimed seats while keeping booking identities private. The deterministic offline adapter uses the same scheduled demo seat layout and prices.

Review saves a connected draft in one transaction through `save_booking_draft`. A stable client-generated UUID identifies retries. The function locks the parent, verifies ownership, editable status and revision, replaces draft children, checks itinerary, party size, seat and bag eligibility, and reprices against the catalogue. An exception rolls back the entire update. Draft seats remain unclaimed. Offline review retains the same typed handoff in memory. The existing confirmation routine remains responsible for final pricing, locks, seat claims and payment state in Phase 06.

### Confirmation transaction

The second migration exposes confirm_demo_payment. Its security-definer body uses an empty search path, qualifies table names and requires auth.uid() to match the locked booking. It validates itinerary, contact presence, passenger count, cabin, availability and the total from catalogue prices. The caller submits the displayed total for comparison. Discounts are absent from this phase.

A draft progresses through pending_payment to payment_failed or confirmed. Retrying a failed result with a new request ID is supported. Repeating the same request and parameters returns the original outcome. A partial unique index permits one successful payment per booking and one confirmed claim per flight/seat. Row locks in stable flight/seat order serialize competing claims. A failed simulation leaves seats unclaimed. A seat conflict aborts the transaction.

Draft-editing operations lock the booking before changing its children. A failed payment permits edits. Confirmation closes the draft. Phase 05 provides the availability projection and pre-payment review. The PRD reserves abandoned and cancelled_demo for later transitions.

### Payment lifecycle and persisted tickets

`/checkout` requires a reviewed draft. The pending selection becomes processing on submit. A definitive rejection releases the request key for a new attempt on the same booking. An uncertain response retains the key and checks for an existing success before retrying. A debug build with `--dart-define=AERVIA_FAIL_FIRST_PAYMENT=true` simulates one decline per opening of checkout. Release builds use the normal simulation. The screen displays success only after persistence and reopens the receipt by booking ID.

Migration `202612110002_payment_receipts.sql` extends the original confirmation routine with the simulated method, reviewed revision and a frozen JSON receipt in the successful attempt. The transaction locks the owner’s parent booking, validates the catalogue and passengers, locks seat rows in a stable order, checks integer IDR and claims seats. The successful response contains the same receipt available through owner-only RLS after restart. Legacy four-argument requests can operate on revision-zero fixtures. A failed draft can be edited and saved again. Confirmed rows stay closed. The unique booking reference is generated from a random UUID and protected by the bookings constraint.

The local adapter serializes writes and uses one versioned SharedPreferences value per booking for its attempt ledger and receipt. Previously confirmed seats appear occupied in the next local cabin query. Local receipts contain passenger display names and the ticket itinerary. Birth dates, booking contacts and payment credentials are excluded. Local demo storage is device-local and accessible to anyone entering that device’s demo. Connected receipts are retrieved from the signed-in account’s database rows. Neither adapter falls back to the other.

`/confirmation/:id` and `/ticket/:id` load a receipt independently of the mutable booking draft. Opening a recent ticket or sharing its summary makes no payment request. Android and iOS expose a narrow share-sheet channel. The ticket barcode is decorative.

### Phase 07 data and navigation

The five branches retain their navigation state in the existing indexed shell. `/trips/:id` loads the receipt by booking ID. Passenger and segment query parameters select a specific digital ticket. A minute timer updates trip countdowns using UTC. New receipts freeze departure and arrival instants and the integer fare, fee, seat and bag totals. Older receipts retain their recorded total and use the historical offsets of the three supported Indonesian airport zones.

Connected trip history pages through successful attempts joined to their owner-visible bookings. After a successful fetch the app can read an encrypted receipt from Android Keystore-backed storage or iOS Keychain when the connection is unavailable. Keys include both account ID and booking ID. Reads recheck the active identity, and session changes invalidate account providers. Local demo receipts remain in the Phase 06 device ledger. The local demo traveller directory uses secure storage in the mobile application. Appearance is a device preference.

Migration `202612110003_travel_library.sql` extends saved-flight uniqueness to owner, flight and cabin. Existing rows acquire the economy default. The saved-route view uses security invoker rights and the existing table policies. Display names are the only editable profile database column exposed to the client. The receipt projection is internal to the existing trusted confirmation transaction.

## Verification boundary

The Flutter entry-point test uses the product router and demo repositories. Session-transition tests inject controllable auth events. Run `python -B supabase/tests/verify_local.py` with PostgreSQL 18 installed to exercise migrations, idempotency, a late transaction rollback and concurrent seat claims in a fresh local cluster. Set `PG_BIN` to the directory containing PostgreSQL tools if needed. A full Supabase Auth/PostgREST integration and iOS startup require separate environment checks.

### Phone access and regional inventory

The account repository sends normalized international numbers to Supabase Auth. Only registration enables account creation on the OTP request. Verification binds the code to the number that requested it. The SDK session event opens protected routes. The native email callback uses the app scheme and the web callback returns to the initiating origin.

The bundled schedule and repeatable SQL seed provide 22 templates across eight airports. Airport records provide the IANA zones for departures and arrivals. Explore loads fares for supported connections from the active search repository.

## Refinement 02 identity and cancellation

Supabase Auth owns PKCE verifier storage, callback processing, refresh and sign-out. The user creation trigger creates the profile keyed by auth.users.id and initializes the display name from signup/provider metadata. The SDK session supplies email and phone. RLS separately scopes profiles, travellers, saved flights, bookings, passengers and receipts. Client caches use the owner ID. Device appearance is stored locally.

The cancel_demo_booking RPC authenticates the caller, locks the owned booking, verifies its reference and successful payment, and takes shared flight locks in deterministic order. The eligibility check uses the current UTC instant after acquiring the locks. One transaction changes the parent status and timestamp, releases its seat claims and inserts a single owner-readable cancellation event. Replaying the same request returns the original timestamp. Another request against an already cancelled booking fails. Ticket reads project the parent status onto the original receipt and passengers. The successful payment record stays immutable. Offline demo payments serialize confirmation and cancellation in one app isolate. On the web an origin-wide Web Lock also serializes tabs and reloads local storage before each mutation. Both implementations write status and request ID together and derive availability from active receipts.
