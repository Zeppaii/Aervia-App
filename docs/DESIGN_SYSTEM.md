# Aervia design system

## Open the studio

Run `flutter run --debug -t lib/main_design_preview.dart -d <device-id>` from the project root. The studio has its own entry point, uses local fixtures, and requires no Supabase session. The application's normal entry point has no import, route or tab for the studio. Profile and release invocations of the preview entry point are rejected.

Use **Kartu** to compare the ticket, fare selection, results, price summary and destination. **Kontrol** exercises actions, validation and selectors. **Gaya** displays the palette, type scale and semantic colors. **Respons** demonstrates the route reveal, progress, skeleton, empty/error states and overlays. The appearance control in the header switches between light and dark.

## Visual reference

In the **Kartu** tab, **Buka hasil demo** opens the product results screen with a local round-trip search. The specimen exercises the date strip, ticket selection, sort order, filters, flight details and itinerary summary using the bundled catalogue.

Select both flights and tap **Pilih tarif** to exercise the booking progress indicator, fare cards, passenger form, cabin map, baggage and review in the same studio. Seat controls target at least 48 logical pixels and the cabin scrolls horizontally when necessary at compact widths. A check marks the active assignment, a group marks another traveller's selection, a person marks an occupied seat, a cross marks a closed seat and a plus marks a paid seat. The cabin plan is drawn from inventory rows and aisle letters. Its outline represents a demo interior.

The original PRD and the two local Skyward recordings identified in PROJECT_SPEC.md informed the components. Sampled two-second frames show a dark route header above lighter content, large airport codes, compact ticket metadata and barcode stubs, a filled selected navigation item, checkout progress and a dotted loading path. Aervia uses its own palette, typography and assets. Exact source timing, easing, font metrics, focus behavior and dark-mode appearance cannot be established from the sampled frames. The durations and accessibility behavior below are Aervia decisions.

## Theme contract

The booking specimen continues from review into method selection, flight-path processing, confirmation and the digital ticket. Run the debug studio with `--dart-define=AERVIA_FAIL_FIRST_PAYMENT=true` to exercise the decline and retry interaction. Confirmation uses the shared ticket component. The e-ticket pairs airport-local times with the traveller, seat, baggage, demo reference and decorative perforated stub.

Use `Aviation.theme` and `Aviation.darkTheme` on MaterialApp. Read `context.colors`, `context.type` and `context.ink` inside widgets. AviationInk is a ThemeExtension that interpolates surface details, readable secondary text and semantic accents across theme changes.

| Role | Implementation |
| --- | --- |
| Brand | Midnight Navy #10213B, Aviation Blue #2463D9, Sky Blue #83B8F8, Soft Blue Surface #F0F5FC, White #FFFFFF |
| Surfaces | Light blue canvas and white paper in light mode. Deep navy canvas and lighter navy paper in dark mode. |
| Feedback | Base success #16845B, warning #A66A00, error #B42318 and Aviation Blue information accents tint the status badges. Readable light/dark success, warning and information text comes from AviationInk. Error comes from ColorScheme. Pair a status color with a meaningful label. |
| Typography | Bundled Plus Jakarta Sans. Display 40/800, page heading 28/800, section 22/700, card title 16/700, body 16/400 or 14/500, caption 12/500, labels 14, 12 and 11/700. Sizes scale with the OS. |
| Spacing | Space provides 4, 8, 12, 16, 20, 24, 32 and 40 logical pixels. |
| Shape | Controls 12, cards 16, large tickets and sheets 20. Pills are reserved for badges and selection. |
| Edges and depth | One-pixel outlines and dividers, two-pixel focused input outline, one soft raised-card shadow. |
| Layout | Minimum control target 48. ContentWidth caps reading width at 600. Use Wrap or a stacked layout at small widths and enlarged text. |

## Components

Import the relevant file under `lib/core/design/`. Features own their models, controllers, navigation decisions and persistence.

| File | Public API and use |
| --- | --- |
| buttons.dart | AerviaButton(label, kind, onPressed, icon, loading) supports primary, secondary, outlined and text styles. A null callback disables the action. Busy actions block resubmission and expose a loading label. AerviaIconButton requires a descriptive label. |
| fields.dart | AerviaField accepts a controller, focus node, validator, keyboard options and change/submission callbacks. FieldKind selects text, password, search or airport presentation. The caller supplies actual search results. SelectField supports helper/error text. DateSelector accepts a date range. PassengerSelector bounds an editable draft and commits on Apply. DropdownSelector<T> returns a typed choice. |
| cards.dart | SurfaceCard supplies paper, padding and optional elevation. FlightInfoCard and TicketCard accept FlightLeg with two localized FlightStop values. RouteIndicator handles narrow layouts. FareOptionCard is controlled by selected/onTap. BookingSummaryCard accepts preformatted line items and total. DestinationCard accepts an optional licensed ImageProvider. |
| navigation.dart | AerviaNavigation accepts NavItem labels and icons, a selected index and onSelect. The calling shell owns the active route. Selected tabs animate the icon and pill and expose the selected state to assistive technology. |
| feedback.dart | OptionChip, StatusBadge, JourneyProgress, LoadingSkeleton and StateMessage cover selection, status, progress and recoverable errors. Use showAerviaSheet<T>, confirmAction and showFeedback for modal selection, confirmation and transient notices. Dismissing a sheet without a result preserves the previous selection. |
| layout.dart | SectionHeader marks headings for accessibility. DesignColumn inserts consistent vertical spacing. ContentWidth aligns and constrains readable content. |
| motion.dart | Reveal fades and translates content on entry. FlightPath draws a dotted connection with endpoint rings. RadarSurface supplies a clipped gradient and range lines behind a header. |

Pass airport-local time strings including zones into flight presentation models. Keep live price validation and booking state transitions in the existing trusted backend. The ticket barcode is decorative and excluded from assistive output. Supply an explicit demo caption on sample itineraries.

## Motion and aircraft integration

### Travel library specimens

Trip cards reuse the radar header, route indicator and perforation. The trip status selector filters persisted bookings. Saving a flight uses a labeled heart with selected and unselected shapes, short scale feedback and selection haptics. Open a result from the studio to exercise the heart and its detail-sheet counterpart. The Phase 07 product captures show the same components with stored itineraries and real catalogue prices. The original Monas illustration and generation prompt are recorded in [destination asset provenance](../assets/destinations/README.md).

Motion defines press feedback at 100 ms, selection at 180 ms, entrances at 280 ms and a single route reveal at 850 ms. Motion.settle decelerates surfaces and Motion.glide carries the route marker along the curve. Use Motion.of or Motion.modal at the point where an animation is built to respect the platform's reduced-motion setting. Loading skeletons also stop ticking when their section is inactive.

The original component audit preceded the aircraft supplied in Refinement Phase 01. FlightPath works independently. To integrate reviewed aircraft artwork, pass a widget through `FlightPath(marker: ...)`, with its intrinsic aspect ratio and intended orientation. The marker travels on the same path as the dotted reveal and fits a 24-pixel envelope. Keep the asset source, license and mobile-size review with the asset. The current endpoint rings have no aircraft semantics.

## Reproduce the visual checks

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub --dart-define=AERVIA_CAPTURE_PREVIEW=true
```

The optional capture flag writes Flutter-rendered PNGs under `build/design-review/`. The widget tests load the bundled typeface and Material icon font. See DEVELOPMENT_PROGRESS.md for the sizes, checks and device limitations actually verified.

## Refinement Phase 01

The opening jet, horizon and wordmark animate as separate layers. The transparent aircraft retains its intrinsic aspect ratio. A reduced-motion launch immediately resolves navigation. Onboarding introduces the catalogue through a destination postcard. The account welcome uses a full-width wing photograph blending into the page, with the three access choices above registration and guest entry. Google displays its availability before selection.

On Home, the populated search form remains the first task. Origin and destination keep independent touch targets and the swap control rotates with the selection. Field tints replace nested outlines. Popular routes use photo strips and recent routes use history rows. Home and Explore use the same DestinationCard with a single crop, adjustable content height, white type and a bottom scrim. The airport code drives its local image.

Trips use paper-coloured tickets with a narrow airline band, route, status and perforated receipt. The trip detail places the ticket action beside the reference. The cancellation sheet describes the affected booking and reserves the confirmation action for Phase 02. The Profile uses a stamped monogram, real trip counts and separate sections for account and travel support. A missing count is displayed separately from zero.

The flight results, cabin, payment and e-ticket keep the established ticket and fare hierarchy. Typography, controls and navigation use shared theme roles. Source images, subjects and usage are documented in the [editorial inventory](../assets/editorial/PROVENANCE.md).

### Research references

The mobile flow uses trip and ticket proximity from the airline references, saved-traveller management from Traveloka and distinct discovery and itinerary surfaces from Airbnb. The Skyward sequences informed the wordmark reveal, persistent navigation, and ticket perforations. [Emirates app](https://www.emirates.com/us/english/book/about-booking-online/emirates-app/), [Qatar Airways app](https://www.qatarairways.com/en/mobile-app.html), [Traveloka Passenger Quick Pick](https://www.traveloka.com/en-id/frequent-flyer), [Airbnb mobile redesign](https://news.airbnb.com/airbnb-2025-summer-release).

The account chooser keeps sign-in and registration distinct, while Explore pairs destinations with starting fares and leaves date selection to search. [Booking.com account entry](https://www.booking.com/signin.html), [Skyscanner discovery and price comparison](https://help.skyscanner.net/hc/en-gb/articles/201150942-How-do-I-find-the-best-prices).

To regenerate refinement frames, run the product capture suite followed by `python tool/collect_final_review.py --refinement`. The saved prior renders and new frames are in `build/product-review/refinement-phase-01/before` and `after`.
