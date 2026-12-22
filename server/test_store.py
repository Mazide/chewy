import base64
import sqlite3
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
from unittest.mock import patch

from server.store import Limits, Store, StoreError

DAY = 24 * 3600


def moment(day, hour, minute=0):
    return datetime(2026, 10, day, hour, minute, tzinfo=timezone.utc).timestamp()


def request():
    return {"firstPhotoAddedAt": "2026-10-29T12:00:00+00:00", "localDate": "2026-10-29",
            "timeZone": "Europe/London", "userInput": {"dishName": "Lunch", "notes": "", "portion": ""},
            "photos": [{"id": "photo-1", "mimeType": "image/png",
                        "dataBase64": base64.b64encode(b"\x89PNG\r\n\x1a\nfixture").decode()}]}


class StoreTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / "queue.sqlite3"
        self.store = Store(self.path)

    def submit(self, key="first", payload=None, meal="meal-1"):
        return self.store.submit(meal, key, payload or request(), "mock", "mock")

    def accept(self, key="first", payload=None, result=None):
        job = self.submit(key, payload)
        claim = self.store.claim(3)
        self.assertTrue(self.store.finish(claim, result=result or {"outcome": "food", "dishName": key}))
        return job

    def test_concurrent_replay_creates_exactly_one_job(self):
        with ThreadPoolExecutor(max_workers=8) as pool:
            jobs = list(pool.map(lambda _: self.submit(), range(16)))
        self.assertEqual(len({job["id"] for job in jobs}), 1)
        self.assertEqual(self.store.meal("meal-1")["pendingJob"]["revision"], 1)
        with self.store.connection() as db:
            self.assertEqual(db.execute("SELECT count(*) FROM jobs").fetchone()[0], 1)

    def test_key_is_bound_to_payload_and_meal(self):
        self.submit()
        changed = request()
        changed["userInput"]["notes"] = "Different recipe"
        for kwargs in ({"payload": changed}, {"meal": "meal-2"}):
            with self.assertRaisesRegex(StoreError, "idempotency_conflict"):
                self.submit(**kwargs)
        self.assertEqual(self.store.meal("meal-1")["pendingJob"]["revision"], 1)

    def test_original_day_and_zone_are_immutable(self):
        self.submit()
        for key, value in (("localDate", "2026-10-30"), ("timeZone", "UTC"),
                           ("firstPhotoAddedAt", "2026-10-29T13:00:00+00:00")):
            changed = request()
            changed[key] = value
            with self.assertRaisesRegex(StoreError, "meal_date_is_immutable"):
                self.submit("correction", changed)

    def test_pending_failed_and_cancelled_revision_keep_previous_photo_and_result(self):
        first = self.accept()
        changed = request()
        changed["photos"][0]["id"] = "new-photo"
        second = self.submit("correction", changed)
        meal = self.store.meal("meal-1")
        self.assertEqual(meal["acceptedJob"]["id"], first["id"])
        self.assertEqual(meal["acceptedJob"]["photos"][0]["id"], "photo-1")
        claim = self.store.claim(3)
        self.store.finish(claim, error="provider_timeout")
        meal = self.store.meal("meal-1")
        self.assertEqual(meal["acceptedJob"]["result"]["dishName"], "first")
        self.assertEqual(meal["pendingJob"]["status"], "failed")
        self.assertEqual(self.store.photo(second["id"], "new-photo")["id"], "new-photo")
        self.store.cancel(second["id"])
        meal = self.store.meal("meal-1")
        self.assertIsNone(meal["pendingJob"])
        self.assertEqual(meal["acceptedJob"]["id"], first["id"])
        self.assertEqual(self.submit("correction", changed)["status"], "cancelled")

    def test_non_food_correction_preserves_accepted_result_and_retains_new_input(self):
        first = self.accept()
        accepted = self.store.meal("meal-1")["acceptedJob"]
        changed = request()
        changed["photos"][0]["id"] = "correction-photo"
        changed["photos"][0]["dataBase64"] = base64.b64encode(b"new-photo-content").decode()
        changed["userInput"]["notes"] = "Please check this new photo"
        correction = self.submit("correction", changed)
        claim = self.store.claim(3)
        result = {"outcome": "non_food"}
        self.assertTrue(self.store.finish(claim, result=result))
        # Duplicate completion cannot promote a rejected correction.
        self.assertFalse(self.store.finish(claim, result=result))
        self.store = Store(self.path)
        self.store.recover()
        meal = self.store.meal("meal-1")
        self.assertEqual(meal["acceptedJob"], accepted)
        self.assertEqual(meal["pendingJob"]["id"], correction["id"])
        self.assertEqual(meal["pendingJob"]["status"], "succeeded")
        self.assertEqual(meal["pendingJob"]["result"], result)
        self.assertEqual(meal["pendingJob"]["userInput"], changed["userInput"])
        self.assertEqual(self.store.photo(correction["id"], "correction-photo"), changed["photos"][0])
        self.assertEqual(self.store.photo(first["id"], "photo-1"), request()["photos"][0])
        self.assertEqual(self.submit("correction", changed), meal["pendingJob"])
        self.assertIsNone(self.store.claim(3))

    def test_first_non_food_is_visible_and_can_be_corrected(self):
        first = self.accept(result={"outcome": "non_food"})
        meal = self.store.meal("meal-1")
        self.assertEqual(meal["acceptedJob"]["id"], first["id"])
        self.assertEqual(meal["acceptedJob"]["result"], {"outcome": "non_food"})
        self.assertIsNone(meal["pendingJob"])
        correction = self.accept("correction", result={"outcome": "food", "dishName": "Lunch"})
        self.assertEqual(self.store.meal("meal-1")["acceptedJob"]["id"], correction["id"])

    def test_food_after_non_food_correction_replaces_result_and_clears_pending(self):
        first = self.accept()
        self.accept("non-food-correction", result={"outcome": "non_food"})
        correction = self.submit("food-correction")
        self.assertEqual(self.store.meal("meal-1")["acceptedJob"]["id"], first["id"])
        result = {"outcome": "food", "dishName": "Updated lunch"}
        self.store.finish(self.store.claim(3), result=result)
        meal = self.store.meal("meal-1")
        self.assertEqual(meal["acceptedJob"]["id"], correction["id"])
        self.assertEqual(meal["acceptedJob"]["result"], result)
        self.assertIsNone(meal["pendingJob"])
        for key in ("firstPhotoAddedAt", "localDate", "timeZone"):
            self.assertEqual(meal[key], request()[key])

    def test_cancel_completed_non_food_correction_keeps_accepted_result(self):
        first = self.accept()
        accepted = self.store.meal("meal-1")["acceptedJob"]
        correction = self.submit("non-food-correction")
        claim = self.store.claim(3)
        self.store.finish(claim, result={"outcome": "non_food"})
        cancelled = self.store.cancel(correction["id"])
        self.assertEqual(cancelled["status"], "cancelled")
        self.assertEqual(self.store.meal("meal-1")["acceptedJob"], accepted)
        self.assertIsNone(self.store.meal("meal-1")["pendingJob"])
        self.assertFalse(self.store.finish(claim, result={"outcome": "food"}))
        self.assertEqual(self.submit("non-food-correction")["status"], "cancelled")
        self.assertEqual(self.store.photo(first["id"], "photo-1"), request()["photos"][0])
        self.assertEqual(self.store.cancel(correction["id"])["status"], "cancelled")

    def test_cancel_cannot_remove_accepted_or_superseded_completed_results(self):
        for outcome in ("food", "non_food"):
            accepted = self.accept(f"accepted-{outcome}", result={"outcome": outcome})
            if outcome == "non_food":
                # This is a pending correction; a newer revision supersedes it.
                self.submit("newer-correction")
            with self.assertRaisesRegex(StoreError, "job_already_completed"):
                self.store.cancel(accepted["id"])
        self.store.delete("meal-1")
        initial = self.submit("initial-non-food", meal="meal-2")
        self.store.finish(self.store.claim(3), result={"outcome": "non_food"})
        with self.assertRaisesRegex(StoreError, "job_already_completed"):
            self.store.cancel(initial["id"])

    def test_newer_revision_fences_old_response(self):
        first = self.submit()
        old_claim = self.store.claim(3)
        second = self.submit("new-version")
        self.assertEqual(self.store.job(first["id"])["status"], "cancelled")
        self.assertFalse(self.store.finish(old_claim, result={"outcome": "food"}))
        self.assertEqual(self.store.meal("meal-1")["pendingJob"]["id"], second["id"])
        self.assertIsNone(self.store.meal("meal-1")["acceptedJob"])

    def test_restart_recovers_in_flight_work_with_new_attempt_fence(self):
        self.accept()
        second = self.submit("new-version")
        old_claim = self.store.claim(3)
        self.store = Store(self.path)
        self.store.recover()
        self.assertEqual(self.store.job(second["id"])["status"], "queued")
        new_claim = self.store.claim(3)
        self.assertEqual(new_claim["attempts"], 2)
        self.assertFalse(self.store.finish(old_claim, result={"outcome": "non_food"}))
        self.assertTrue(self.store.finish(new_claim, result={"outcome": "food"}))
        self.assertIsNone(self.store.claim(3))

    def test_attempt_budget_survives_repeated_crashes(self):
        job = self.submit()
        for _ in range(3):
            self.assertIsNotNone(self.store.claim(3))
            self.store.recover()
        self.assertIsNone(self.store.claim(3))
        self.assertEqual(self.store.job(job["id"])["status"], "failed")
        self.assertEqual(self.store.job(job["id"])["error"], "attempts_exhausted")

    def test_mock_mode_does_not_claim_paid_jobs_after_restart(self):
        paid = self.store.submit("meal-1", "paid", request(), "gemini", "gemini-3.8-flash")
        self.store.recover()
        self.assertIsNone(self.store.claim(3, "mock"))
        self.assertEqual(self.store.job(paid["id"])["status"], "queued")
        self.assertEqual(self.store.claim(3, "gemini")["id"], paid["id"])

    def test_retry_keeps_same_revision_and_persists_error_and_delay(self):
        job = self.submit()
        claim = self.store.claim(3)
        self.store.finish(claim, error="provider_rate_limited", retry=True)
        self.assertEqual(self.store.job(job["id"])["status"], "queued")
        self.assertIsNone(self.store.claim(3))
        with self.store.connection(write=True) as db:
            db.execute("UPDATE jobs SET available_at=0")
        claim = self.store.claim(3)
        self.assertEqual(claim["attempts"], 2)
        self.store.finish(claim, result={"outcome": "food"})
        self.assertEqual(self.store.job(job["id"])["revision"], 1)

    def test_delete_purges_all_snapshots_and_blocks_replay_and_late_result(self):
        first = self.accept()
        second = self.submit("correction")
        claim = self.store.claim(3)
        self.store.delete("meal-1")
        self.assertFalse(self.store.finish(claim, result={"outcome": "food"}))
        for action in (lambda: self.store.job(first["id"]), lambda: self.store.job(second["id"]),
                       lambda: self.store.photo(first["id"], "photo-1"), lambda: self.submit(),
                       lambda: self.submit("fresh-key")):
            with self.assertRaisesRegex(StoreError, "meal_deleted"):
                action()
        with self.store.connection() as db:
            rows = db.execute("SELECT request,result,error,attempt_token FROM jobs").fetchall()
            self.assertTrue(all(all(value is None for value in row) for row in rows))
        self.store.delete("meal-1")  # Idempotent deletion.

    # MARK: The limits of a day

    def send(self, number, at, installation="phone-1", limits=Limits(each=2), zone="Europe/London", meal=None):
        with patch("server.store.time.time", return_value=at):
            return self.store.submit(meal or f"meal-{number}", f"key-{number}", {**request(), "timeZone": zone},
                                     "mock", "mock", installation, limits)

    def refused(self, *args, **kwargs):
        with self.assertRaises(StoreError) as refusal:
            self.send(*args, **kwargs)
        self.assertEqual((refusal.exception.code, refusal.exception.status), ("daily_limit_reached", 429))
        return refusal.exception.retry_after

    def test_a_day_of_an_installation_has_its_limit(self):
        # Summer time in London: its day ends at 23:00 UTC.
        first = self.send(1, moment(20, 8))
        self.send(2, moment(20, 9))
        self.assertEqual(self.refused(3, moment(20, 21)), 2 * 3600)
        with self.assertRaisesRegex(StoreError, "meal_not_found"):
            self.store.meal("meal-3")
        # The same request again is not another analysis; a correction is.
        self.assertEqual(self.send(1, moment(20, 21))["id"], first["id"])
        self.refused(4, moment(20, 21), meal="meal-1")
        # Other phones have days of their own, and a deleted meal does not give its analysis back.
        self.send(5, moment(20, 21), installation="phone-2")
        self.store.delete("meal-1")
        self.refused(3, moment(20, 22, 59))
        self.send(3, moment(20, 23))

    def test_the_day_ends_at_the_midnight_of_the_person(self):
        for number, (zone, at, left) in enumerate((
                ("Pacific/Kiritimati", moment(20, 9, 30), 1800), ("Pacific/Honolulu", moment(20, 9, 30), 1800),
                # The clocks go back on this day, so it is an hour longer.
                ("Europe/London", moment(24, 23), 25 * 3600))):
            with self.subTest(zone=zone):
                self.send(f"{number}-a", at, installation=zone, limits=Limits(each=1), zone=zone)
                self.assertEqual(
                    self.refused(f"{number}-b", at, installation=zone, limits=Limits(each=1), zone=zone), left)

    def test_all_installations_together_have_a_limit_too(self):
        limits = Limits(each=0, total=3)
        for number in range(3):
            self.send(number, moment(20, 22), installation=f"phone-{number}", limits=limits)
        self.assertEqual(self.refused(3, moment(20, 22), installation="phone-3", limits=limits), 2 * 3600)
        # What was refused for everybody was not taken from the day of this phone.
        with self.store.connection() as db:
            self.assertEqual(db.execute("SELECT count(*) FROM usage WHERE installation='phone-3'").fetchone()[0], 0)
        self.send(3, moment(21, 0), installation="phone-3", limits=limits)

    def test_no_limit_is_no_limit(self):
        for number in range(30):
            self.send(number, moment(20, 8), limits=Limits())

    # MARK: How long it is kept

    def test_what_was_sent_long_ago_is_removed_with_its_rows(self):
        old = self.send(1, moment(1, 8))
        self.store.finish(self.store.claim(3), result={"outcome": "food", "dishName": "Old lunch"})
        self.send(2, moment(1, 8))
        self.store.delete("meal-2")
        # A meal corrected later keeps what was sent later.
        self.send(3, moment(1, 9), meal="corrected", installation="phone-3")
        fresh = self.send(4, moment(20, 9), meal="corrected", installation="phone-3")
        self.assertTrue(self.store.purge(moment(10, 0)))
        for gone in (lambda: self.store.job(old["id"]), lambda: self.store.photo(old["id"], "photo-1"),
                     lambda: self.store.meal("meal-1"), lambda: self.store.meal("meal-2")):
            with self.assertRaisesRegex(StoreError, "not_found"):
                gone()
        self.assertEqual(self.store.meal("corrected")["pendingJob"]["id"], fresh["id"])
        with self.store.connection() as db:
            self.assertEqual(db.execute("SELECT count(*) FROM requests").fetchone()[0], 1)
        self.assertNotIn(b"Old lunch", self.path.read_bytes())
        self.assertFalse(self.store.purge(moment(10, 0)), "there is nothing left to remove")

    def test_a_meal_can_be_corrected_after_its_photos_were_removed(self):
        self.send(1, moment(1, 8))
        accepted = self.store.claim(3)
        self.store.finish(accepted, result={"outcome": "food"})
        self.store.purge(moment(10, 0))
        again = self.send(2, moment(20, 8), meal="meal-1")
        self.assertEqual((again["status"], again["revision"]), ("queued", 1))

    def test_an_accepted_answer_goes_before_a_later_failed_correction(self):
        self.send(1, moment(1, 8))
        self.store.finish(self.store.claim(3), result={"outcome": "food"})
        later = self.send(2, moment(20, 8), meal="meal-1")
        self.store.purge(moment(10, 0))
        meal = self.store.meal("meal-1")
        self.assertIsNone(meal["acceptedJob"])
        self.assertEqual(meal["pendingJob"]["id"], later["id"])

    def test_the_counters_of_past_days_are_removed(self):
        self.send(1, moment(18, 8))
        self.send(2, moment(20, 8))
        with patch("server.store.time.time", return_value=moment(20, 9)):
            self.store.purge(moment(1, 0))
        with self.store.connection() as db:
            self.assertEqual({row["day"] for row in db.execute("SELECT day FROM usage")}, {"2026-10-20"})

    # MARK: A phone that takes everything back

    def test_everything_of_an_installation_is_forgotten(self):
        mine = [self.send(1, moment(20, 8)), self.send(2, moment(20, 8))]
        claim = self.store.claim(3)
        other = self.send(3, moment(20, 8), installation="phone-2")
        self.store.forget("phone-1")
        self.assertFalse(self.store.finish(claim, result={"outcome": "food"}), "the late answer has nowhere to go")
        for job in mine:
            with self.assertRaisesRegex(StoreError, "job_not_found"):
                self.store.job(job["id"])
        self.assertEqual(self.store.job(other["id"])["status"], "queued")
        self.store.forget("phone-1")  # Nothing is left, which is fine.
        # The day still remembers how much it had, and the next one is open for the same meals.
        self.refused(4, moment(20, 9), meal="meal-1")
        self.assertEqual(self.send(5, moment(21, 9), meal="meal-1")["revision"], 1)

    def test_a_database_from_before_installations_opens(self):
        path = Path(self.temp.name) / "old.sqlite3"
        old = sqlite3.connect(path)
        old.executescript("""
            CREATE TABLE meals (
                id TEXT PRIMARY KEY, first_photo_at TEXT NOT NULL,
                local_date TEXT NOT NULL, time_zone TEXT NOT NULL,
                revision INTEGER NOT NULL DEFAULT 0,
                accepted_job_id TEXT, pending_job_id TEXT, deleted INTEGER NOT NULL DEFAULT 0
            );
            INSERT INTO meals(id,first_photo_at,local_date,time_zone,revision)
                VALUES('meal-1','2026-10-29T12:00:00+00:00','2026-10-29','Europe/London',4);
        """)
        old.close()
        self.store = Store(path)
        self.assertEqual(self.submit()["revision"], 5)
        self.assertEqual(Store(path).meal("meal-1")["pendingJob"]["revision"], 5)


if __name__ == "__main__":
    unittest.main()
