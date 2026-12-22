"""Local development API: python3.11 -m server.app. No third-party dependencies.

It listens on this computer only. `python3.11 -m server.phone` opens it to the owner's phone.
"""

import argparse
import base64
import binascii
import fcntl
import hmac
import json
import os
import re
import signal
import threading
import time
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from . import local_model
from .analyzer import AnalysisError, analyze
from .store import Limits, Store, StoreError

# Leave room for the prompt/schema within Gemini's 20 MB inline-request limit.
MAX_BODY = 18 * 1024 * 1024
MAX_PHOTO = 3 * 1024 * 1024
MAX_ATTEMPTS = 3
IDENTIFIER = re.compile(r"[A-Za-z0-9_-]{1,80}\Z")
LOOPBACK = frozenset({"localhost", "127.0.0.1"})
# What the answer may name foods in. A request that does not say is one of the older, Russian app.
LANGUAGES = ("en", "ru")
# The app tells the person who gets the photos and for how long, before the first one leaves the phone:
# chewy/chewy/Logic/Consent.swift. A provider outside this computer needs the person's word for it.
OUTSIDERS = frozenset({"gemini"})
KEEP_DAYS = 30
# New analyses in a day: of one installation, and of all of them together.
DAILY_EACH, DAILY_TOTAL = 20, 500
# The app takes the same alphabet: chewy/chewy/Logic/ServerLink.swift.
TOKEN = re.compile(r"[A-Za-z0-9._~-]{16,256}\Z")
HOST_NAME = re.compile(r"(?=.{1,253}\Z)[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*\Z")
# A model on this computer answers in its own time; a paid service is not waited for.
TIMEOUT = {"mock": 30, "gemini": 30, "ollama": 240}


def validate_request(data):
    required = {"firstPhotoAddedAt", "localDate", "timeZone", "photos"}
    if not isinstance(data, dict) or not required <= data.keys() or data.keys() - required - {"userInput", "language"}:
        raise StoreError("invalid_request_fields", 400)
    if "language" in data and data["language"] not in LANGUAGES:
        raise StoreError("invalid_language", 400)
    if any(not isinstance(data[key], str) for key in required - {"photos"}):
        raise StoreError("invalid_date", 400)
    try:
        added = datetime.fromisoformat(data["firstPhotoAddedAt"].replace("Z", "+00:00"))
        zone = ZoneInfo(data["timeZone"])
        if added.tzinfo is None or added.astimezone(zone).date().isoformat() != data["localDate"]:
            raise ValueError()
    except (ValueError, ZoneInfoNotFoundError, OverflowError):
        raise StoreError("invalid_date", 400) from None
    photos = data["photos"]
    if not isinstance(photos, list) or not 1 <= len(photos) <= 6:
        raise StoreError("expected_one_to_six_photos", 400)
    seen = set()
    for photo in photos:
        if not isinstance(photo, dict) or set(photo) != {"id", "mimeType", "dataBase64"}:
            raise StoreError("invalid_photo_fields", 400)
        if not isinstance(photo["id"], str) or not IDENTIFIER.fullmatch(photo["id"]) or photo["id"] in seen:
            raise StoreError("invalid_photo_id", 400)
        seen.add(photo["id"])
        if not isinstance(photo["dataBase64"], str) or len(photo["dataBase64"]) > ((MAX_PHOTO + 2) // 3) * 4:
            raise StoreError("photo_too_large", 413)
        try:
            raw = base64.b64decode(photo["dataBase64"], validate=True)
        except (binascii.Error, ValueError):
            raise StoreError("invalid_photo_encoding", 400) from None
        if len(raw) > MAX_PHOTO:
            raise StoreError("photo_too_large", 413)
        mime = photo["mimeType"]
        valid = ((mime == "image/jpeg" and raw.startswith(b"\xff\xd8\xff"))
                 or (mime == "image/png" and raw.startswith(b"\x89PNG\r\n\x1a\n"))
                 or (mime == "image/webp" and raw.startswith(b"RIFF") and raw[8:12] == b"WEBP"))
        if not valid:
            raise StoreError("unsupported_or_invalid_image", 400)
    user_input = data.get("userInput", {})
    limits = {"dishName": 160, "notes": 2000, "portion": 120}
    if not isinstance(user_input, dict) or user_input.keys() - limits.keys():
        raise StoreError("invalid_user_input", 400)
    if any(not isinstance(value, str) or len(value) > limits[key] for key, value in user_input.items()):
        raise StoreError("invalid_user_input", 400)
    return {**data, "firstPhotoAddedAt": added.astimezone(timezone.utc).isoformat(),
            "userInput": {key: user_input.get(key, "").strip() for key in limits}}


class Worker(threading.Thread):
    """Analyses what waits, one after another, and every hour removes what was kept for `keep` seconds."""

    def __init__(self, store, *, provider="mock", api_key=None, analyzer=analyze, timeout=30, keep=None):
        super().__init__(name="chewy-analysis", daemon=True)
        self.store, self.api_key, self.analyzer, self.timeout = store, api_key, analyzer, timeout
        self.provider, self.keep = provider, keep
        self.purge_at = 0
        self.stopped = threading.Event()
        self.wake = threading.Event()

    def run(self):
        while not self.stopped.is_set():
            try:
                if self.keep and time.time() >= self.purge_at:
                    self.store.purge(time.time() - self.keep)
                    self.purge_at = time.time() + 3600
                claim = self.store.claim(MAX_ATTEMPTS, self.provider)
            except Exception:
                print("Queue storage error; retrying.", flush=True)
                self.stopped.wait(1)
                continue
            if not claim:
                self.wake.wait(0.5)
                self.wake.clear()
                continue
            try:
                result = self.analyzer(claim["request"], provider=claim["provider"],
                                       api_key=self.api_key, model=claim["model"], timeout=self.timeout)
                completion = {"result": result}
            except AnalysisError as error:
                completion = {"error": error.code,
                              "retry": error.retryable and claim["attempts"] < MAX_ATTEMPTS}
            except Exception:
                completion = {"error": "internal_analysis_error"}
            # Retain the outcome through transient storage errors. Never repeat the
            # paid provider request just because saving its result failed.
            while True:
                try:
                    self.store.finish(claim, **completion)
                    break
                except Exception:
                    print("Cannot save analysis outcome; retrying storage.", flush=True)
                    if self.stopped.wait(1):
                        return

    def stop(self):
        self.stopped.set()
        self.wake.set()


def make_server(store, *, port=8787, provider="mock", model="gemini-3.8-flash", worker=None,
                hosts=(), token=None, limits=Limits()):
    """`hosts` are the names a private proxy on this computer may forward, besides loopback.
    With a `token` every call has to bring it."""
    if provider == "mock":
        model = "mock-no-recognition-v1"
    known_hosts = LOOPBACK | set(hosts)
    # Photos take their time to arrive, and a person may take them back meanwhile. A call that began
    # before a deletion does not put anything back after it.
    gate, deleted = threading.Lock(), {}

    def delete(name, remove):
        with gate:
            now = time.monotonic()
            for old in [old for old, moment in deleted.items() if moment < now - 3600]:
                del deleted[old]
            deleted[name] = now
            remove()

    class Handler(BaseHTTPRequestHandler):
        server_version = "ChewyLocal/1"

        def setup(self):
            super().setup()
            self.connection.settimeout(20)

        def log_message(self, *_args):
            pass

        def reply(self, status, body, content_type="application/json; charset=utf-8", headers=()):
            raw = body if isinstance(body, bytes) else json.dumps(body, ensure_ascii=False).encode()
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(raw)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Connection", "close")
            for name, value in headers:
                self.send_header(name, value)
            origin = self.headers.get("Origin")
            if origin and self.allowed_origin(origin):
                self.send_header("Access-Control-Allow-Origin", origin)
                self.send_header("Vary", "Origin")
                self.send_header("Access-Control-Allow-Methods", "GET,POST,DELETE,OPTIONS")
                self.send_header("Access-Control-Allow-Headers", "Authorization,Content-Type,Idempotency-Key,"
                                                                 "X-Chewy-Consent,X-Chewy-Installation")
            self.end_headers()
            self.close_connection = True
            self.wfile.write(raw)

        @staticmethod
        def allowed_origin(origin):
            try:
                parsed = urlsplit(origin)
                return parsed.scheme == "http" and parsed.hostname in LOOPBACK
            except ValueError:
                return False

        def authorized(self):
            scheme, _, word = self.headers.get("Authorization", "").partition(" ")
            return scheme.lower() == "bearer" and hmac.compare_digest(
                word.strip().encode("utf-8", "replace"), token.encode())

        def installation(self):
            """Which phone calls. Those that do not say share one name, and with it one daily limit."""
            name = self.headers.get("X-Chewy-Installation", "")
            if name and not IDENTIFIER.fullmatch(name):
                raise StoreError("invalid_installation", 400)
            return name

        def drain(self):
            """Reads what a refused caller is still sending: closed earlier, the connection
            breaks and the caller never sees the refusal."""
            try:
                left = min(int(self.headers.get("Content-Length", "0")), MAX_BODY)
            except ValueError:
                return
            while left > 0 and (part := self.rfile.read(min(left, 65536))):
                left -= len(part)

        def dispatch(self):
            began = time.monotonic()
            try:
                try:
                    host = urlsplit("http://" + self.headers.get("Host", "")).hostname
                except ValueError:
                    host = None
                if host not in known_hosts:
                    raise StoreError("invalid_host", 403)
                if self.headers.get("Origin") and not self.allowed_origin(self.headers["Origin"]):
                    raise StoreError("origin_not_allowed", 403)
                if self.command == "OPTIONS":
                    return self.reply(200, {})
                if token and not self.authorized():
                    self.drain()
                    raise StoreError("unauthorized", 401)
                path = urlsplit(self.path).path
                if self.command == "GET" and path in {"/", "/health"}:
                    return self.reply(200, {"status": "ok", "service": "chewy-local", "provider": provider})
                meal_match = re.fullmatch(r"/v1/meals/([A-Za-z0-9_-]{1,80})(/analyses)?", path)
                job_match = re.fullmatch(r"/v1/jobs/([A-Za-z0-9_-]{1,80})(/cancel)?", path)
                photo_match = re.fullmatch(r"/v1/jobs/([A-Za-z0-9_-]{1,80})/photos/([A-Za-z0-9_-]{1,80})", path)
                if self.command == "DELETE" and path == "/v1/installation":
                    if not (name := self.installation()):
                        raise StoreError("invalid_installation", 400)
                    delete(("installation", name), lambda: store.forget(name))
                    return self.reply(200, {"deleted": True})
                if self.command == "GET" and photo_match:
                    photo = store.photo(*photo_match.groups())
                    return self.reply(200, base64.b64decode(photo["dataBase64"]), photo["mimeType"])
                if meal_match:
                    meal_id, suffix = meal_match.groups()
                    if self.command == "GET" and not suffix:
                        return self.reply(200, store.meal(meal_id))
                    if self.command == "DELETE" and not suffix:
                        delete(("meal", meal_id), lambda: store.delete(meal_id))
                        return self.reply(200, {"deleted": True, "mealId": meal_id})
                    if self.command == "POST" and suffix:
                        if provider in OUTSIDERS and self.headers.get("X-Chewy-Consent") != provider:
                            self.drain()
                            raise StoreError("consent_required", 403)
                        key = self.headers.get("Idempotency-Key", "")
                        if not re.fullmatch(r"[A-Za-z0-9_-]{1,128}", key):
                            raise StoreError("invalid_idempotency_key", 400)
                        name = self.installation()
                        data = validate_request(self.read_json())
                        with gate:
                            if any(deleted.get(gone, 0) >= began
                                   for gone in (("meal", meal_id), ("installation", name))):
                                raise StoreError("meal_deleted", 410)
                            job = store.submit(meal_id, key, data, provider, model, name, limits)
                        if worker:
                            worker.wake.set()
                        return self.reply(202, job)
                if job_match:
                    job_id, suffix = job_match.groups()
                    if self.command == "GET" and not suffix:
                        return self.reply(200, store.job(job_id))
                    if self.command == "POST" and suffix:
                        return self.reply(200, store.cancel(job_id))
                raise StoreError("route_not_found", 404)
            except StoreError as error:
                later = [("Retry-After", str(error.retry_after))] if error.retry_after else []
                self.reply(error.status, {"error": {"code": error.code, "message": error.code}}, headers=later)
            except (BrokenPipeError, ConnectionResetError, TimeoutError):
                pass
            except Exception:
                self.reply(500, {"error": {"code": "internal_error", "message": "Request failed"}})

        def read_json(self):
            if self.headers.get_content_type() != "application/json":
                raise StoreError("expected_application_json", 415)
            if self.headers.get("Transfer-Encoding") or len(self.headers.get_all("Content-Length", [])) != 1:
                raise StoreError("expected_content_length", 400)
            try:
                size = int(self.headers["Content-Length"])
            except ValueError:
                raise StoreError("invalid_content_length", 400) from None
            if not 0 < size <= MAX_BODY:
                raise StoreError("request_too_large", 413)
            raw = self.rfile.read(size)
            if len(raw) != size:
                raise StoreError("incomplete_body", 400)
            try:
                return json.loads(raw)
            except (ValueError, UnicodeDecodeError):
                raise StoreError("invalid_json", 400) from None

        do_GET = dispatch
        do_POST = dispatch
        do_DELETE = dispatch
        do_OPTIONS = dispatch

    return ThreadingHTTPServer(("127.0.0.1", port), Handler)


def default_model(provider):
    if provider == "ollama":
        return os.environ.get("OLLAMA_MODEL", local_model.DEFAULT_MODEL)
    return os.environ.get("GEMINI_MODEL", "gemini-3.8-flash")


def host_name(text):
    if not HOST_NAME.fullmatch(text.lower()):
        raise argparse.ArgumentTypeError("must be a host name without a scheme or a port")
    return text.lower()


def positive_seconds(text):
    try:
        seconds = float(text)
    except ValueError:
        seconds = 0
    if not 0 < seconds <= 3600:
        raise argparse.ArgumentTypeError("must be a number of seconds up to 3600")
    return seconds


def whole_number(least):
    def read(text):
        if not text.isascii() or not text.isdigit() or not least <= int(text) <= 1_000_000:
            raise argparse.ArgumentTypeError(f"must be a whole number from {least}")
        return int(text)
    return read


def add_guards(parser):
    """The limits of a day and the time photos are kept, for this program and for the one that opens it to a phone."""
    parser.add_argument("--daily-limit", type=whole_number(0), default=DAILY_EACH, metavar="N",
                        help="new analyses one installation may start in its day; 0 is no limit "
                             "(default: %(default)s)")
    parser.add_argument("--daily-total", type=whole_number(0), default=DAILY_TOTAL, metavar="N",
                        help="new analyses all installations together may start in a UTC day; 0 is no limit "
                             "(default: %(default)s)")
    parser.add_argument("--keep-days", type=whole_number(1), default=KEEP_DAYS, metavar="N",
                        help="after how many days photos, notes and answers are deleted (default: %(default)s, "
                             "which is what the app promises)")


def model_problem(model):
    """Why the local model cannot answer, in words for the terminal; None when it can."""
    try:
        local_model.check(model)
    except AnalysisError as error:
        return {
            "provider_model_not_found": f"Ollama has no model {model}. Get it: ollama pull {model}",
            "provider_model_without_vision": f"{model} cannot look at photos. Choose a vision model with --model.",
            "invalid_provider_config": "OLLAMA_HOST or --model is not valid.",
        }.get(error.code, "Ollama does not answer. Start it: open -a Ollama")
    return None


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8787)
    parser.add_argument("--data-dir", type=Path, default=Path(__file__).resolve().parent / ".data")
    parser.add_argument("--provider", choices=list(TIMEOUT), default="mock")
    parser.add_argument("--model", help="model of the provider (default: GEMINI_MODEL or OLLAMA_MODEL, "
                                        "then the one this project was tried with)")
    parser.add_argument("--timeout", type=positive_seconds, metavar="SECONDS",
                        help="how long one answer of the model may take")
    parser.add_argument("--allow-host", type=host_name, action="append", default=[], metavar="NAME",
                        help="also answer calls a private proxy forwards under this name; needs a token")
    parser.add_argument("--token-file", type=Path, metavar="PATH",
                        help="file with the token every call has to bring (or CHEWY_SERVER_TOKEN)")
    add_guards(parser)
    args = parser.parse_args(argv)
    model = args.model or default_model(args.provider)
    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if args.provider == "gemini" and not api_key:
        parser.error("GEMINI_API_KEY is required for --provider gemini")
    token = os.environ.get("CHEWY_SERVER_TOKEN", "").strip()
    if args.token_file:
        try:
            token = args.token_file.read_text().strip()
        except (OSError, UnicodeDecodeError):
            parser.error("Cannot read the token file")
    if (token or args.token_file) and not TOKEN.fullmatch(token):
        parser.error("The token must be 16 to 256 characters of A-Z a-z 0-9 . _ ~ -")
    if args.allow_host and not token:
        parser.error("--allow-host opens the server to other devices, so it needs a token")
    if args.provider == "ollama" and (problem := model_problem(model)):
        parser.error(problem)
    os.umask(0o077)
    args.data_dir.mkdir(parents=True, exist_ok=True)
    lock = (args.data_dir / "server.lock").open("a")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        parser.error("Another server is using this data directory")
    store = Store(args.data_dir / "chewy.sqlite3")
    # Bind before recovering jobs so a port conflict cannot change persisted state.
    try:
        server = make_server(store, port=args.port, provider=args.provider, model=model,
                             hosts=args.allow_host, token=token or None,
                             limits=Limits(args.daily_limit, args.daily_total))
    except OSError:
        parser.error("Cannot listen on the requested local port")
    store.recover()
    worker = Worker(store, provider=args.provider, api_key=api_key,
                    timeout=args.timeout or TIMEOUT[args.provider], keep=args.keep_days * 24 * 3600)
    worker.start()
    def stop(_signum, _frame):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop)
    print(f"Chewy local API: http://127.0.0.1:{server.server_port} (provider={args.provider})", flush=True)
    try:
        server.serve_forever(poll_interval=0.25)
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
        worker.stop()
        # A paid answer on its way is worth waiting for. The local model starts again
        # at the next launch: `recover` puts an unfinished job back into the queue.
        worker.join(timeout=35 if args.provider == "gemini" else 1)
        lock.close()


if __name__ == "__main__":
    main()
