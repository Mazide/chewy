"""Loopback-only HTTP/CLI tests; mock and blocking fake analyzers never call Gemini."""

import base64
import copy
import io
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from contextlib import redirect_stderr
from unittest.mock import Mock, patch
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from server import app
from server.analyzer import AnalysisError, analyze
from server.app import Worker, make_server
from server.store import Limits, Store


IMAGE = b"\x89PNG\r\n\x1a\nsynthetic-test-image"


class HTTPTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.store = Store(Path(self.directory.name) / "test.sqlite3")
        self.server = make_server(self.store, port=0)
        self.thread = threading.Thread(target=self.server.serve_forever, args=(0.01,), daemon=True)
        self.thread.start()
        self.addCleanup(self.close_server)
        self.base_url = f"http://127.0.0.1:{self.server.server_port}"
        self.body = {
            "firstPhotoAddedAt": "2026-10-28T23:59:00-04:00",
            "localDate": "2026-10-28", "timeZone": "America/New_York",
            "photos": [{"id": "photo-1", "mimeType": "image/png",
                        "dataBase64": base64.b64encode(IMAGE).decode()}],
            "userInput": {"dishName": "", "notes": "", "portion": ""},
        }

    def close_server(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join(timeout=3)

    def start_worker(self, analyzer=analyze):
        worker = Worker(self.store, analyzer=analyzer)
        worker.start()
        self.addCleanup(self.stop_worker, worker)
        return worker

    @staticmethod
    def stop_worker(worker):
        worker.stop()
        worker.join(timeout=3)
        if worker.is_alive():
            raise AssertionError("Test worker failed to stop")

    def request(self, path, *, method="GET", body=None, headers=None):
        request_headers = {"Content-Type": "application/json"}
        request_headers.update(headers or {})
        data = None if body is None else json.dumps(body).encode()
        request = Request(self.base_url + path, data=data, method=method, headers=request_headers)
        try:
            response = urlopen(request, timeout=3)
        except HTTPError as error:
            response = error
        with response:
            raw = response.read()
            value = json.loads(raw) if response.headers.get_content_type() == "application/json" else raw
            return response.status, response.headers, value

    def submit(self, body=None, key="request-1"):
        return self.request("/v1/meals/meal-1/analyses", method="POST",
                            body=self.body if body is None else body,
                            headers={"Idempotency-Key": key})

    def test_post_get_replay_conflict_and_photo_download(self):
        status, _, job = self.submit()
        self.assertEqual(status, 202)
        self.assertEqual(job["status"], "queued")
        self.assertNotIn("dataBase64", json.dumps(job))
        _, _, replay = self.submit()
        self.assertEqual(replay["id"], job["id"])
        _, _, stored = self.request(f"/v1/jobs/{job['id']}")
        self.assertEqual(stored, job)
        _, _, meal = self.request("/v1/meals/meal-1")
        self.assertEqual(meal["localDate"], "2026-10-28")
        self.assertEqual(meal["timeZone"], "America/New_York")
        self.assertEqual(meal["pendingJob"]["id"], job["id"])
        self.assertIsNone(meal["acceptedJob"])
        status, headers, photo = self.request(job["photos"][0]["url"])
        self.assertEqual((status, headers.get_content_type(), photo), (200, "image/png", IMAGE))
        self.assertEqual(headers["Cache-Control"], "no-store")
        changed = copy.deepcopy(self.body)
        changed["userInput"]["notes"] = "A correction"
        status, _, error = self.submit(changed)
        self.assertEqual((status, error["error"]["code"]), (409, "idempotency_conflict"))

    def test_non_food_correction_keeps_previous_result_and_exposes_new_photos(self):
        _, _, first = self.submit()
        self.store.finish(self.store.claim(3), result={"outcome": "food", "dishName": "Lunch"})
        _, _, original = self.request("/v1/meals/meal-1")
        changed = copy.deepcopy(self.body)
        changed_image = IMAGE + b"-correction"
        changed["photos"][0] = {
            "id": "correction-photo", "mimeType": "image/png",
            "dataBase64": base64.b64encode(changed_image).decode(),
        }
        changed["userInput"]["notes"] = "New details"
        status, _, correction = self.submit(changed, key="correction")
        self.assertEqual(status, 202)
        self.store.finish(self.store.claim(3), result={"outcome": "non_food"})
        status, _, meal = self.request("/v1/meals/meal-1")
        self.assertEqual(status, 200)
        self.assertEqual(meal["acceptedJob"], original["acceptedJob"])
        self.assertEqual(meal["pendingJob"]["id"], correction["id"])
        self.assertEqual(meal["pendingJob"]["status"], "succeeded")
        self.assertEqual(meal["pendingJob"]["result"]["outcome"], "non_food")
        self.assertEqual(meal["pendingJob"]["userInput"], changed["userInput"])
        self.assertEqual(self.request(first["photos"][0]["url"])[2], IMAGE)
        self.assertEqual(self.request(meal["pendingJob"]["photos"][0]["url"])[2], changed_image)
        self.assertEqual(self.request(f"/v1/jobs/{correction['id']}")[2], meal["pendingJob"])
        self.assertEqual(self.submit(changed, key="correction")[2], meal["pendingJob"])
        # Explicit deletion still purges both the accepted and rejected revisions.
        self.assertEqual(self.request("/v1/meals/meal-1", method="DELETE")[0], 200)
        for job in (first, correction):
            self.assertEqual(self.request(job["photos"][0]["url"])[0], 410)
            self.assertEqual(self.request(f"/v1/jobs/{job['id']}")[0], 410)

    def test_cancel_completed_non_food_correction_via_http(self):
        _, _, first = self.submit()
        self.store.finish(self.store.claim(3), result={"outcome": "food", "dishName": "Lunch"})
        _, _, correction = self.submit(key="correction")
        self.store.finish(self.store.claim(3), result={"outcome": "non_food"})
        status, _, cancelled = self.request(f"/v1/jobs/{correction['id']}/cancel", method="POST")
        self.assertEqual((status, cancelled["status"]), (200, "cancelled"))
        _, _, meal = self.request("/v1/meals/meal-1")
        self.assertEqual(meal["acceptedJob"]["id"], first["id"])
        self.assertIsNone(meal["pendingJob"])
        status, _, error = self.request(f"/v1/jobs/{first['id']}/cancel", method="POST")
        self.assertEqual((status, error["error"]["code"]), (409, "job_already_completed"))

    def test_first_non_food_result_is_returned_without_a_pending_correction(self):
        _, _, job = self.submit()
        self.store.finish(self.store.claim(3), result={"outcome": "non_food"})
        status, _, meal = self.request("/v1/meals/meal-1")
        self.assertEqual(status, 200)
        self.assertEqual(meal["acceptedJob"]["id"], job["id"])
        self.assertEqual(meal["acceptedJob"]["result"]["outcome"], "non_food")
        self.assertIsNone(meal["pendingJob"])
        self.assertEqual(self.request(meal["acceptedJob"]["photos"][0]["url"])[2], IMAGE)

    def test_cors_allows_local_prototype_and_blocks_foreign_origin_and_host(self):
        origin = "http://localhost:6006"
        status, headers, _ = self.request("/v1/meals/meal-1/analyses", method="OPTIONS",
                                         headers={"Origin": origin})
        self.assertEqual(status, 200)
        self.assertEqual(headers["Access-Control-Allow-Origin"], origin)
        self.assertIn("Idempotency-Key", headers["Access-Control-Allow-Headers"])
        for request_headers in ({"Origin": "https://example.com"}, {"Host": "example.com"}):
            with self.subTest(headers=request_headers):
                status, headers, _ = self.request("/health", headers=request_headers)
                self.assertEqual(status, 403)
                self.assertIsNone(headers.get("Access-Control-Allow-Origin"))

    def open_with(self, **options):
        """Starts the server of the test again, now with a token or a name of a proxy."""
        self.close_server()
        self.server = make_server(self.store, port=0, **options)
        self.thread = threading.Thread(target=self.server.serve_forever, args=(0.01,), daemon=True)
        self.thread.start()
        self.base_url = f"http://127.0.0.1:{self.server.server_port}"

    def test_with_a_token_every_route_needs_it(self):
        token = "phone-token-0123456789"
        self.open_with(token=token)
        opened = {"Authorization": "Bearer " + token}
        body = json.dumps({**self.body, "userInput": {"notes": "x" * 200_000}})
        routes = [("GET", "/"), ("GET", "/health"), ("GET", "/v1/meals/meal-1"), ("DELETE", "/v1/meals/meal-1"),
                  ("GET", "/v1/jobs/job-1"), ("POST", "/v1/jobs/job-1/cancel"), ("GET", "/v1/jobs/job-1/photos/photo-1"),
                  ("POST", "/v1/meals/meal-1/analyses"), ("GET", "/nothing-here")]
        wrong = [{}, {"Authorization": ""}, {"Authorization": "Bearer"}, {"Authorization": "Bearer wrong"},
                 {"Authorization": "Basic " + token}, {"Authorization": token}, {"Authorization": f"Bearer {token}x"}]
        for method, path in routes:
            for headers in wrong if path == "/health" else wrong[:1]:
                with self.subTest(method=method, path=path, headers=headers):
                    sent = json.loads(body) if method == "POST" else None
                    status, _, error = self.request(path, method=method, headers=headers, body=sent)
                    self.assertEqual((status, error["error"]["code"]), (401, "unauthorized"))
        self.assertEqual(self.request("/v1/meals/meal-1", headers=opened)[0], 404)
        status, _, health = self.request("/health", headers=opened)
        self.assertEqual((status, health["service"], health["provider"]), (200, "chewy-local", "mock"))
        status, _, job = self.request("/v1/meals/meal-1/analyses", method="POST", body=self.body,
                                      headers={**opened, "Idempotency-Key": "request-1"})
        self.assertEqual((status, job["status"]), (202, "queued"))
        # A browser asks before it may send the header, so the question itself carries none.
        status, headers, _ = self.request("/health", method="OPTIONS", headers={"Origin": "http://localhost:6006"})
        self.assertEqual(status, 200)
        self.assertIn("Authorization", headers["Access-Control-Allow-Headers"])

    def test_only_a_named_host_is_let_in_besides_loopback(self):
        self.open_with(hosts=["mac.tail.ts.net"], token="phone-token-0123456789")
        opened = {"Authorization": "Bearer phone-token-0123456789"}
        for host, expected in (("mac.tail.ts.net", 200), ("MAC.tail.ts.net:8444", 200), ("127.0.0.1", 200),
                               ("other.tail.ts.net", 403), ("mac.tail.ts.net.example.com", 403), ("", 403)):
            with self.subTest(host=host):
                self.assertEqual(self.request("/health", headers={**opened, "Host": host})[0], expected)

    def test_a_phone_over_its_limit_hears_when_to_come_back(self):
        self.open_with(limits=Limits(each=1, total=2))
        phone = {"X-Chewy-Installation": "2A4F9C1E-0000-4000-8000-000000000001"}

        def send(number, headers):
            return self.request(f"/v1/meals/meal-{number}/analyses", method="POST", body=self.body,
                                headers={"Idempotency-Key": f"request-{number}", **headers})
        self.assertEqual(send(1, phone)[0], 202)
        status, headers, error = send(2, phone)
        self.assertEqual((status, error["error"]["code"]), (429, "daily_limit_reached"))
        self.assertTrue(0 < int(headers["Retry-After"]) <= 25 * 3600)
        # Calls without a name share one day, so leaving the name out opens nothing.
        self.assertEqual(send(3, {})[0], 202)
        self.assertEqual(send(4, {})[0], 429)
        self.assertEqual(send(5, {"X-Chewy-Installation": "phone-5"})[2]["error"]["code"], "daily_limit_reached")
        self.assertEqual(send(6, {"X-Chewy-Installation": "no spaces, please"})[2]["error"]["code"],
                         "invalid_installation")

    def test_a_phone_can_take_everything_back(self):
        phone = {"X-Chewy-Installation": "phone-1"}
        _, _, job = self.request("/v1/meals/meal-1/analyses", method="POST", body=self.body,
                                 headers={"Idempotency-Key": "request-1", **phone})
        self.assertEqual(self.request("/v1/installation", method="DELETE")[2]["error"]["code"], "invalid_installation")
        self.assertEqual(self.request("/v1/installation", method="DELETE", headers={"X-Chewy-Installation": "phone-2"})[0],
                         200)
        self.assertEqual(self.request(f"/v1/jobs/{job['id']}")[0], 200)
        status, _, answer = self.request("/v1/installation", method="DELETE", headers=phone)
        self.assertEqual((status, answer), (200, {"deleted": True}))
        self.assertEqual(self.request(f"/v1/jobs/{job['id']}")[0], 404)
        self.assertEqual(self.request(job["photos"][0]["url"])[0], 404)
        self.assertEqual(self.request("/v1/meals/meal-1")[0], 404)

    def test_photos_on_their_way_do_not_come_back_after_a_deletion(self):
        """The person takes everything back while the server is still reading their photos."""
        phone = {"X-Chewy-Installation": "phone-1"}
        send = lambda key: self.request("/v1/meals/meal-1/analyses", method="POST", body=self.body,
                                        headers={"Idempotency-Key": key, **phone})
        original = app.validate_request
        for number, (path, status) in enumerate((("/v1/installation", 200), ("/v1/meals/meal-1", 404))):
            reading, go_on, answers = threading.Event(), threading.Event(), []

            def slow(data):
                reading.set()
                go_on.wait(5)
                return original(data)
            with self.subTest(deleted=path), patch.object(app, "validate_request", side_effect=slow):
                upload = threading.Thread(target=lambda: answers.append(send(f"request-{number}")))
                upload.start()
                self.assertTrue(reading.wait(3))
                self.assertEqual(self.request(path, method="DELETE", headers=phone)[0], status)
                go_on.set()
                upload.join(timeout=3)
                self.assertEqual((answers[0][0], answers[0][2]["error"]["code"]), (410, "meal_deleted"))
                self.assertEqual(self.request("/v1/meals/meal-1")[0], 404)
        # Whoever changes their mind once more may send the same meal again.
        self.assertEqual(send("request-0")[0], 202)

    def test_photos_go_to_an_outside_provider_only_with_consent_to_it(self):
        self.open_with(provider="gemini")
        send = lambda **headers: self.request("/v1/meals/meal-1/analyses", method="POST", body=self.body,
                                              headers={"Idempotency-Key": "request-1", **headers})
        for headers in ({}, {"X-Chewy-Consent": ""}, {"X-Chewy-Consent": "other"}):
            with self.subTest(headers=headers):
                status, _, error = send(**headers)
                self.assertEqual((status, error["error"]["code"]), (403, "consent_required"))
        self.assertEqual(self.request("/v1/meals/meal-1")[0], 404, "nothing of the refused call is kept")
        self.assertEqual(send(**{"X-Chewy-Consent": "gemini"})[0], 202)

    def test_the_worker_removes_what_was_kept_long_enough(self):
        self.submit()
        self.store.finish(self.store.claim(3), result={"outcome": "food"})
        with self.store.connection(write=True) as db:
            db.execute("UPDATE jobs SET created_at=created_at-3600")
        for keep, expected in ((7200, 200), (1800, 404)):
            worker = Worker(self.store, keep=keep)
            worker.start()
            deadline = time.monotonic() + 5
            while not worker.purge_at and time.monotonic() < deadline:
                time.sleep(0.01)
            self.stop_worker(worker)
            self.assertEqual(self.request("/v1/meals/meal-1")[0], expected)

    def test_the_app_promises_what_the_server_keeps(self):
        """The consent page names the time and the provider; both live in the app too."""
        words = (Path(__file__).resolve().parent.parent / "chewy/chewy/Logic/Consent.swift").read_text()
        self.assertIn(f"static let keepDays = {app.KEEP_DAYS}\n", words)
        for provider in app.OUTSIDERS:
            self.assertRegex(words, rf"\bcase {provider}\b")

    def test_the_command_line_refuses_an_open_door_and_a_bad_token(self):
        folder = Path(self.directory.name)
        (folder / "short").write_text("short")
        (folder / "good").write_text("phone-token-0123456789\n")
        cases = [
            (["--allow-host", "mac.tail.ts.net"], {}, "needs a token"),
            (["--allow-host", "https://mac.tail.ts.net"], {}, "must be a host name"),
            (["--token-file", str(folder / "short")], {}, "16 to 256 characters"),
            (["--token-file", str(folder / "missing")], {}, "Cannot read the token file"),
            ([], {"CHEWY_SERVER_TOKEN": "has a space in the middle"}, "16 to 256 characters"),
            (["--timeout", "0"], {}, "number of seconds"),
            (["--keep-days", "0"], {}, "whole number from 1"),
            (["--daily-limit", "-1"], {}, "whole number from 0"),
            (["--daily-total", "many"], {}, "whole number from 0"),
            (["--provider", "gemini"], {}, "GEMINI_API_KEY is required"),
        ]
        for arguments, extra, message in cases:
            with self.subTest(arguments=arguments):
                error = io.StringIO()
                with patch.dict(os.environ, {"CHEWY_SERVER_TOKEN": "", "GEMINI_API_KEY": "", **extra}), \
                        redirect_stderr(error), self.assertRaises(SystemExit) as stopped:
                    app.main(["--data-dir", str(folder / "data"), *arguments])
                self.assertEqual(stopped.exception.code, 2)
                self.assertIn(message, error.getvalue())
        self.assertFalse((folder / "data").exists())

    def test_the_command_line_says_what_the_local_model_lacks(self):
        for code, message in (("provider_network_error", "open -a Ollama"), ("provider_model_not_found", "ollama pull qwen:4b"),
                              ("provider_model_without_vision", "cannot look at photos")):
            error = io.StringIO()
            with self.subTest(code=code), patch.object(app.local_model, "check", side_effect=AnalysisError(code)), \
                    redirect_stderr(error), self.assertRaises(SystemExit):
                app.main(["--data-dir", self.directory.name, "--provider", "ollama", "--model", "qwen:4b"])
            self.assertIn(message, error.getvalue())
            self.assertNotIn("Traceback", error.getvalue())

    def test_invalid_requests_never_create_a_meal(self):
        status, _, error = self.request("/v1/meals/meal-1/analyses", method="POST", body=self.body)
        self.assertEqual((status, error["error"]["code"]), (400, "invalid_idempotency_key"))
        invalid_image = copy.deepcopy(self.body)
        invalid_image["photos"][0]["dataBase64"] = base64.b64encode(b"not-an-image").decode()
        invalid_day = {**self.body, "localDate": "2026-10-29"}
        for body in (invalid_image, invalid_day, {**self.body, "photos": []}, {**self.body, "language": "de"},
                     {**self.body, "language": None}, {**self.body, "tongue": "en"}):
            with self.subTest(body=body):
                self.assertEqual(self.submit(body)[0], 400)
        status, _, error = self.request("/v1/meals/meal-1/analyses", method="POST", body=self.body,
                                       headers={"Idempotency-Key": "request-1", "Content-Type": "text/plain"})
        self.assertEqual((status, error["error"]["code"]), (415, "expected_application_json"))
        self.assertEqual(self.request("/v1/meals/meal-1")[0], 404)

    def test_the_language_belongs_to_the_request(self):
        self.start_worker()
        status, _, job = self.submit({**self.body, "language": "en"})
        self.assertEqual(status, 202)
        # The same photos asked for in another language are another request.
        self.assertEqual(self.submit()[2]["error"]["code"], "idempotency_conflict")
        self.assertEqual(self.submit({**self.body, "language": "en"})[2]["id"], job["id"])
        deadline = time.monotonic() + 5
        while self.request(f"/v1/jobs/{job['id']}")[2]["status"] != "succeeded" and time.monotonic() < deadline:
            time.sleep(0.02)
        result = self.request(f"/v1/jobs/{job['id']}")[2]["result"]
        self.assertEqual(result["unknowns"], ["The local mock does not recognize photos."])

    def test_real_cli_wait_completes_with_explicit_mock_evidence(self):
        self.start_worker()
        image = Path(self.directory.name) / "meal.png"
        image.write_bytes(IMAGE)
        env = {**os.environ, "NO_PROXY": "127.0.0.1,localhost", "no_proxy": "127.0.0.1,localhost"}
        process = subprocess.run(
            [sys.executable, str(Path(__file__).with_name("submit.py")), str(image),
             "--base-url", self.base_url, "--wait", "--timeout", "5", "--time-zone", "Europe/London"],
            capture_output=True, text=True, timeout=10, env=env,
        )
        self.assertEqual(process.returncode, 0, process.stderr)
        job = json.loads(process.stdout)
        self.assertEqual((job["status"], job["attempts"]), ("succeeded", 1))
        self.assertEqual(job["result"]["provenance"]["provider"], "mock")
        self.assertEqual(job["result"]["outcome"], "insufficient_evidence")
        _, _, meal = self.request(f"/v1/meals/{job['mealId']}")
        self.assertEqual(meal["acceptedJob"]["id"], job["id"])
        self.assertIsNone(meal["pendingJob"])
        self.assertEqual(meal["timeZone"], "Europe/London")

    def test_storage_retries_do_not_repeat_the_provider_call(self):
        saved = threading.Event()
        original_finish = self.store.finish
        attempts = []

        def transient_finish(claim, **completion):
            attempts.append(claim["id"])
            if len(attempts) <= 2:
                raise sqlite3.OperationalError("database is locked")
            result = original_finish(claim, **completion)
            saved.set()
            return result

        analyzer = Mock(side_effect=lambda request, **_options: analyze(request, provider="mock"))
        with patch.object(self.store, "finish", side_effect=transient_finish):
            self.start_worker(analyzer)
            _, _, job = self.submit()
            self.assertTrue(saved.wait(5), "Worker did not retry persistence")
            _, _, completed = self.request(f"/v1/jobs/{job['id']}")
        self.assertEqual((completed["status"], completed["attempts"]), ("succeeded", 1))
        self.assertEqual(attempts, [job["id"]] * 3)
        analyzer.assert_called_once()

    def check_inflight_invalidation(self, delete):
        entered, release = threading.Event(), threading.Event()

        def blocked_analyzer(request, **_options):
            entered.set()
            if not release.wait(5):
                raise AssertionError("Test did not release analyzer")
            return analyze(request, provider="mock")

        worker = self.start_worker(blocked_analyzer)
        self.addCleanup(release.set)
        _, _, job = self.submit()
        self.assertTrue(entered.wait(3), "Worker did not claim submitted job")
        if delete:
            self.assertEqual(self.request("/v1/meals/meal-1", method="DELETE")[0], 200)
        else:
            status, _, cancelled = self.request(f"/v1/jobs/{job['id']}/cancel", method="POST")
            self.assertEqual((status, cancelled["status"]), (200, "cancelled"))
        # Join proves the response has reached finish(), so assertions cannot race it.
        worker.stop()
        release.set()
        worker.join(timeout=3)
        self.assertFalse(worker.is_alive())
        if delete:
            self.assertEqual(self.request("/v1/meals/meal-1")[0], 410)
            self.assertEqual(self.request(f"/v1/jobs/{job['id']}")[0], 410)
            self.assertEqual(self.request(job["photos"][0]["url"])[0], 410)
            with self.store.connection() as db:
                row = db.execute("SELECT status,request,result FROM jobs WHERE id=?", (job["id"],)).fetchone()
                self.assertEqual(tuple(row), ("cancelled", None, None))
        else:
            _, _, cancelled = self.request(f"/v1/jobs/{job['id']}")
            self.assertEqual(cancelled["status"], "cancelled")
            self.assertIsNone(cancelled["result"])
            _, _, meal = self.request("/v1/meals/meal-1")
            self.assertIsNone(meal["acceptedJob"])
            self.assertIsNone(meal["pendingJob"])

    def test_cancel_during_provider_call_prevents_late_commit(self):
        self.check_inflight_invalidation(delete=False)

    def test_delete_during_provider_call_prevents_late_commit_and_photo_access(self):
        self.check_inflight_invalidation(delete=True)


if __name__ == "__main__":
    unittest.main()
