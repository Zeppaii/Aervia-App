# Aervia product specification

The primary source is the [final PRD v1.0](references/AERVIA_PRD_Final_v1.0.docx), dated 10 December 2026. The Phase 01 brief commissions local project initialization. Aervia is the working name. The end product is a functional demo covering authentication, seeded flight search, fare selection, passengers, optional seats and baggage, review, simulated payment, confirmation and persisted Trips.

## Reference direction

The PRD's first Skyward sequence moves from a dark centered wordmark through illustrated login and flight-path loading to a ticket-led trip view and home search. Its second sequence connects a date strip and stacked flight cards to passenger progress, a vertical cabin map, review, processing and confirmation. Match the framing and motion using original branding and licensed assets. Two local recordings showing Skyward were sampled every four seconds. The owner will supply the designated reference media before Phase 02. The PRD governs Phase 01.

| Local recording | Direct observations |
| --- | --- |
| Reference 1 | Centered wordmark on a dark gradient, illustrated upper hero above a rounded white login panel, a dotted path over a blurred loading surface, and a persistent bottom navigation bar. |
| Reference 2 | Dark route header, compact date strip, stacked ticket cards with barcodes, progress steps above passenger and cabin views, a pinned bottom total/action row and a summary card after confirmation. |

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

## Phase 03 screen and route contracts

- The entry route / shows the Aervia wordmark and the existing FlightPath reveal. The three-page /onboarding flow stores completion only when the user finishes or skips. A valid restored account can enter Home immediately after the reveal.
- /login, /register and /forgot implement email and password entry with validation. The SDK handles email confirmation and recovery callbacks through dev.aervia.app://auth/callback. The recovery route /reset updates the password. Offline builds offer an explicit local-demo entry and collect no account credentials.
- `/home`, `/explore`, `/trips`, `/saved` and `/profile` are the five tab routes. Explore, Trips, Saved and Profile each have an interim screen. Profile lets users sign out or leave the local demo. The existing `/airports` catalogue remains guarded.
- The Home panel supports one-way and round-trip travel, searchable airport selection and swap, date constraints, one to nine passengers and economy/business cabin. Seeded CGK–DPS routes are curated shortcuts. Recent searches restore the form. An original blue landscape accompanies the Bali destination and entry screens.
- Named route `flight-results` uses `/search/results?from=CGK&to=DPS&depart=YYYY-MM-DD&pax=1&cabin=economy`. Round trips add `return=YYYY-MM-DD`. Dates identify local departure days. The results screen reconstructs and validates `SearchCriteria`. “Ubah pencarian” restores the current dates, route, party and cabin to the Home form.

## Phase 04 flight results

The date strip displays the lowest eligible starting fare per person for each nearby departure day. Its calendar opens other dates. The route header, date strip, navy airline strips and perforated ticket cards follow the sampled Skyward results sequence. Aircraft information appears only when the inventory provides it. Details show the airport names, airport-local times, duration, known connection and fare benefits.

The local demo includes Jakarta, Denpasar and Surabaya, three fictional carriers and 12 route templates. They generate 28 days of demonstration schedules from the current Jakarta date. Selaras flights omit Sundays. The SQL seed materializes the same templates for its seed date and retains the two original foundation flights. Dates outside available inventory show an empty state. Re-running the local seed extends the connected catalogue.

The list supports recommended, cheapest, fastest and earliest departures. Recommended sorts by starting fare plus IDR 2,000 per journey minute and IDR 150,000 per stop. Equal scores use departure instant and flight ID. Filters combine by intersection. Multiple airlines within the airline filter combine by union. Prices are whole IDR per passenger including fees, and time ranges use the local hour at each endpoint with an exclusive upper bound.

Round trips require an outbound selection followed by a reversed return that departs after the outbound arrival. Changing a travel date clears the affected selection. The summary totals the cheapest eligible cabin fare for each chosen segment times the party size. `FlightSelection` exposes both segments, their fare IDs and the validated criteria to Phase 05.

## Phase 05 booking

**Pilih tarif** opens a booking draft from the selected itinerary. Each segment has its own fare family. Each passenger can have one optional seat and one additional baggage option on each segment. The five steps are fare, passengers, seats, baggage and review. The progress indicator and back action preserve entries.

The passenger form collects the legal name and date of birth for each traveller and one contact email and phone for the party. The displayed passenger type uses age on the outbound date. Authenticated users can fill a passenger from their own saved traveller profiles. Domestic demo travel uses the existing name and birth-date identity fields.

The scheduled demo flights use a business section with two seats on either side of the aisle and an economy section with three. The interface shows the selected cabin's actual inventory. The original foundation flights retain their six-row economy inventory. Seat state is expressed through symbols, text for assistive technologies and color. A passenger can deselect a seat or proceed without one. Seat assignments and baggage add-ons follow their passenger and flight when the itinerary changes.

**Tinjau draf** opens the pre-payment summary. It shows fare families, passengers, contact details, individual seats and baggage, and the whole-party IDR breakdown. Fares and taxes apply per passenger per segment. The seat and baggage lines charge only for each chosen option. Phase 06 receives the draft ID, segment and fare IDs, passenger numbers, extras, currency and preview total.

## Phase 06 payment and digital itinerary

**Pilih pembayaran** opens four simulated methods. QRIS, Virtual Account, E-wallet and debit/credit card require only a method selection. The payment amount covers the entire party and all segments. The processing screen uses the dotted flight path. A declined simulation offers retry, another method or a return to the editable review. If a response is lost, **Periksa status** checks the persisted booking before replaying the request.

Confirmation shows the Aervia reference, party, seats, trip dates and simulated total. The digital ticket switches between passengers and legs, showing the local departure and arrival dates and times, cabin, fare, allowance and extra baggage. A decorative barcode and the DEMO BOOKING label accompany the boarding disclaimer. The platform share sheet receives only a route summary, flight identifiers, dates and demo reference. The Perjalanan tab can reopen the most recent confirmation. Full trip management belongs to Phase 07.

## Phase 07 travel library

Perjalanan lists the current account's confirmed demo itineraries or the bookings on the local demo device. Mendatang includes journeys in progress until the final scheduled arrival. Selesai begins at that arrival. Dibatalkan requires a stored cancellation status. Selecting a trip opens every segment, traveller, fare, seat, baggage allowance and simulated payment receipt. Selecting a passenger opens that passenger's ticket for the chosen leg.

Jelajah covers Jakarta, Denpasar, Surabaya, Medan, Yogyakarta, Makassar, Balikpapan and Lombok. The last five destinations have a seeded service in both directions to Jakarta in both cabins. Starting economy fares come from the cheapest eligible flight found over the seven-day catalogue window. Selecting a destination or route returns to the Home form and preserves the current dates, party and cabin. The origin can be changed there.

The heart in a result or its detail sheet saves a flight and cabin. Simpan displays the current starting price. Its fare action checks availability again and starts a one-way draft for one passenger, as labeled on the button. Departed or missing options remain removable. Profil supports display-name editing, saved traveller management, device appearance and help. Language and currency are displayed as Bahasa Indonesia and IDR.

## Account access

Connected travellers can register or sign in with email and password or a verified phone number. Phone sign-in requests an SMS code for an existing account. Registration asks for a display name and allows a new account. The profile displays the account email or phone number. Offline travellers enter the device-local demo explicitly.

## Refinement 02 functional contract

Connected accounts support verified email signup, password recovery, configured Google account selection and SMS OTP. Access and saved records follow the Supabase user ID. The welcome screen exposes Google availability according to development configuration. Local access is a separate guest mode. The payment receipt remains historical evidence after cancellation. Only a confirmed demo booking whose every departure is still in the future is eligible. One confirmation cancels the whole party and every segment, timestamps the change, releases its claims and moves the booking into the Cancelled category.
