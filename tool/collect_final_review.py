"""Collect unmodified Flutter-rendered frames after a successful capture run."""
import argparse
from pathlib import Path
from shutil import copyfile

source = Path(__file__).resolve().parents[1] / "build/product-review"
frames = {
    "splash": "splash",
    "onboarding": "onboarding",
    "login": "login",
    "registration": "registration",
    "phone-verification": "phone-verification",
    "password-recovery": "recovery",
    "home": "home-light",
    "home-compact-dark": "home-compact-dark",
    "airport-picker-compact": "airport-keyboard-compact",
    "date-picker": "calendar",
    "passenger-selector": "passenger-selector",
    "flight-results": "results-light",
    "flight-results-compact": "results-compact-dark",
    "sorting": "sorting",
    "filter-compact": "results-filter-compact",
    "flight-details": "results-detail",
    "fare-selection": "booking-fare",
    "passenger-details": "booking-passengers",
    "passenger-keyboard-compact": "booking-passenger-keyboard",
    "seat-selection": "booking-seats",
    "seat-selection-compact": "booking-seats-compact-dark",
    "baggage": "booking-baggage",
    "booking-review": "booking-review",
    "payment": "payment-method",
    "payment-processing": "payment-processing",
    "payment-retry": "payment-failed",
    "booking-confirmation": "payment-confirmation",
    "e-ticket": "payment-ticket",
    "e-ticket-compact": "payment-ticket-dark",
    "my-trips": "trips-light",
    "trip-details": "trip-details",
    "explore": "explore-light",
    "saved-flights": "saved-flights",
    "profile": "profile-light",
    "saved-travellers": "saved-travellers",
    "settings-dark": "settings-dark",
}
parser = argparse.ArgumentParser(description=__doc__)
phase = parser.add_mutually_exclusive_group()
phase.add_argument('--phase02', action='store_true', help='Collect cancellation confirmation, submission and historical tickets')
phase.add_argument('--refinement', action='store_true', help='Collect Refinement Phase 01 frames')
options = parser.parse_args()
target = source / 'final'
if options.refinement:
    target = source / 'refinement-phase-01' / 'after'
    frames.update({
        'splash-approach': 'splash-approach', 'welcome': 'welcome',
        'google-entry': 'google-entry', 'phone-entry': 'phone-entry',
        'email-verification': 'email-verification', 'home-destination': 'home-destination',
        'cancel-preview': 'cancel-preview', 'profile-support': 'profile-support', 'profile-with-trips': 'profile-with-trips',
        **{f'welcome-{w}': f'welcome-{w}' for w in (320, 360, 390, 430, 480)},
    })
if options.phase02:
    target = source / 'refinement-phase-02'
    frames = {f'{mode}-{state}': f'phase02-{mode}-{state}'
              for mode in ('light', 'compact-dark')
              for state in ('confirm', 'loading', 'error', 'success', 'ticket')}
missing = [name for name in frames.values() if not (source / f"{name}.png").is_file()]
if missing:
    raise SystemExit("Missing Flutter captures: " + ", ".join(missing))
target.mkdir(parents=True, exist_ok=True)
for label, name in frames.items():
    copyfile(source / f"{name}.png", target / f"{label}.png")
print(f"Collected {len(frames)} screenshots in {target}")
