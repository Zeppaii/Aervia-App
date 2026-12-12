"""Two browser tabs submit the same offline fixture against a local Flutter web build."""
import json
from datetime import datetime, timedelta, timezone
from uuid import uuid4
from playwright.sync_api import sync_playwright

ORIGIN = "http://127.0.0.1:8080/"
booking = str(uuid4())
reference = "AV-L-" + booking[:8].upper()
depart = datetime.now(timezone.utc) + timedelta(days=3)
arrive = depart + timedelta(hours=2)
receipt = {
    "id": booking, "reference": reference, "status": "confirmed",
    "confirmed": datetime.now(timezone.utc).isoformat(), "local": True,
    "total": 1005000, "method": "qris", "legs": [{
        "flight": "local-browser-fixture", "origin": "CGK", "destination": "DPS",
        "number": "AV207", "airline": "Aervia Demo Air",
        "departUtc": depart.isoformat(), "arriveUtc": arrive.isoformat(),
        "depart": (depart + timedelta(hours=7)).isoformat(),
        "arrive": (arrive + timedelta(hours=8)).isoformat(),
        "originZone": "Asia/Jakarta", "destinationZone": "Asia/Makassar",
        "minutes": 120, "stops": 0, "cabin": "economy", "family": "Flex",
        "benefits": [], "people": [{"name": "Demo Browser", "seat": "4A", "kg": 0}]
    }]
}
key = "flutter.aervia.demo.checkout.v1." + booking
record = {"receipt": receipt, "attempts": {"browser-fixture": {"success": True}}}

def button(page, name):
    return page.get_by_role("button", name=name, exact=True).first

with sync_playwright() as pw:
    browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader"])
    context = browser.new_context(viewport={"width": 390, "height": 844})
    pages = [context.new_page(), context.new_page()]
    pages[0].goto(ORIGIN)
    pages[0].evaluate("""([key, value]) => {
      localStorage.setItem('flutter.aervia.onboarded', 'true');
      localStorage.setItem(key, value);
    }""", [key, json.dumps(json.dumps(record))])
    for page in pages:
        page.goto(ORIGIN)
        page.locator("flt-semantics-placeholder").dispatch_event("click", timeout=60000)
        button(page, "Masuk ke demo lokal").click(timeout=45000)
        page.get_by_role("button", name="Cari penerbangan").first.wait_for()
        page.evaluate("id => {location.hash = '/trips/' + id}", booking)
        button(page, "Opsi pembatalan").click(timeout=30000)
    pages[0].evaluate("""() => {
      navigator.locks.request('aervia.demo.checkout.v1', () =>
        new Promise(resolve => { window.releaseTestLock = resolve; }));
    }""")
    pages[0].wait_for_function("typeof window.releaseTestLock === 'function'")
    try:
        for page in pages:
            button(page, "Konfirmasi pembatalan").click()
            button(page, "Membatalkan…").wait_for()
    finally:
        pages[0].evaluate("() => window.releaseTestLock()")
    button(pages[0], "Lihat perjalanan dibatalkan").wait_for()
    pages[1].get_by_label("Dialog").get_by_text("Pesanan sudah dibatalkan.", exact=True).wait_for()
    persisted = pages[1].evaluate("key => JSON.parse(JSON.parse(localStorage.getItem(key)))", key)
    assert persisted["attempts"] == record["attempts"]
    assert persisted["receipt"]["status"] == "cancelled_demo"
    assert persisted["receipt"]["cancelledAt"] and persisted["cancellationRequest"]
    print(f"Chromium {browser.version}: two tabs serialized cancellation, one success, one rejection, original payment intact.")
    browser.close()
