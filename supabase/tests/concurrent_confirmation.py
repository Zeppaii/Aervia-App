"""Run against a disposable seeded database only, via the isolated test runner."""
import subprocess
import time
from pathlib import Path


def verify(psql_binary, env):
    args = [str(psql_binary), "-X", "-qAt", "-v", "ON_ERROR_STOP=1", "-d", "postgres"]

    def query(sql, **options):
        result = subprocess.run(args, input=sql, text=True, capture_output=True,
                              env=env, check=False, timeout=20, **options)
        if result.returncode:
            raise AssertionError(result.stderr)
        return result.stdout.strip()

    fixture = Path(__file__).with_name("confirmation.sql").read_text()
    # Use the same two owners and seat as the rollback-only regression.
    query(fixture.split("-- Inject a late failure", 1)[0] + "\ncommit;")
    statements = []
    for n, amount in [(1, 4010000), (2, 1005000)]:
        owner = f"20000000-0000-4000-8000-00000000000{n}"
        booking = f"30000000-0000-4000-8000-00000000000{n}"
        statements.append(
            f"begin; set local role authenticated; set local request.jwt.claim.sub='{owner}';"
            f"select (public.confirm_demo_payment('{booking}',gen_random_uuid(),{amount},true)).succeeded;"
        )

    first = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                             stderr=subprocess.PIPE, text=True, env=env)
    second = None
    try:
        first.stdin.write(statements[0] + "\n\\echo HELD\n")
        first.stdin.flush()
        while (line := first.stdout.readline()) and line.strip() != "HELD":
            pass
        assert line, "First transaction did not acquire the seat"
        second = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE, text=True, env={**env, "PGAPPNAME": "aervia_competitor"})
        second.stdin.write(statements[1] + "\ncommit;\n")
        second.stdin.close()
        deadline = time.monotonic() + 10
        while query("select count(*) from pg_stat_activity where application_name='aervia_competitor' and wait_event_type='Lock';") != "1":
            if time.monotonic() >= deadline:
                raise AssertionError("Competing transaction did not wait for the lock")
            time.sleep(.05)
        first.stdin.write("commit;\n\\q\n")
        first.stdin.flush()
        assert first.wait(timeout=10) == 0
        assert second.wait(timeout=10) != 0 and "Seat unavailable" in second.stderr.read()
        assert query("select count(*) from public.payment_attempts where succeeded;") == "1"
        assert query("select count(*) from public.booking_seats where booking_id='30000000-0000-4000-8000-000000000002' and claimed;") == "0"
        print("Concurrent confirmation passed: one receipt, competing transaction rolled back.")
    finally:
        for child in (first, second):
            if child and child.poll() is None:
                child.kill()
                child.wait()

    query(Path(__file__).with_name("cancellation.sql").read_text())
    owner = "20000000-0000-4000-8000-000000000001"
    other = "20000000-0000-4000-8000-000000000002"
    booking = "30000000-0000-4000-8000-000000000001"
    ref = query(f"select booking_reference from public.bookings where id='{booking}'")
    key = "61000000-0000-4000-8000-000000000001"
    actor = f"set local role authenticated; set local request.jwt.claim.sub='{owner}';"
    cancel = f"select public.cancel_demo_booking('{booking}','{ref}','{key}')->>'cancelledAt';"
    first = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env)
    second = None
    try:
        first.stdin.write(f"begin;{actor}{cancel}\n\\echo HELD\n")
        first.stdin.flush()
        stamp = first.stdout.readline().strip()
        assert stamp and first.stdout.readline().strip() == "HELD", "Cancellation did not acquire the booking"
        second = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                  text=True, env={**env,"PGAPPNAME":"aervia_cancel_retry"})
        second.stdin.write(f"begin;{actor}{cancel}commit;\n")
        second.stdin.close()
        deadline = time.monotonic() + 10
        while query("select count(*) from pg_stat_activity where application_name='aervia_cancel_retry' and wait_event_type='Lock'") != "1":
            if time.monotonic() > deadline:
                raise AssertionError("Duplicate cancellation did not wait")
            time.sleep(.05)
        first.stdin.write("commit;\n\\q\n")
        first.stdin.flush()
        assert first.wait(timeout=10) == 0
        assert second.wait(timeout=10) == 0 and second.stdout.read().strip() == stamp
    finally:
        for child in (first, second):
            if child and child.poll() is None:
                child.kill()
                child.wait()

    assert query("select count(*) from public.booking_cancellations") == "1"
    assert query(f"select count(*) from public.booking_seats where booking_id='{booking}' and claimed") == "0"
    assert query(f"select count(*) from public.payment_attempts where booking_id='{booking}' and succeeded and receipt is not null") == "1"
    assert query(statements[1]+"commit;") == "t"  # other owner now claims the released seat
    assert query(f"begin;{actor}{cancel}commit;") == stamp
    assert query("select count(*) from public.booking_seats where claimed") == "1"
    assert query(f"begin;set local role authenticated;set local request.jwt.claim.sub='{other}';select count(*) from public.booking_cancellations;commit;") == "0"
    result = subprocess.run(args,input=f"begin;{actor}select public.cancel_demo_booking('{booking}','{ref}',gen_random_uuid());",
                            env=env,text=True,capture_output=True,timeout=10)
    assert result.returncode and "Already cancelled" in result.stderr
    print("Cancellation passed: authorization, rollback, concurrent replay, round-trip release, one-way rebooking and retained payment.")
