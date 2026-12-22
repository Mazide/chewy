"""The launcher for the phone, with a stand-in for Tailscale. No route is opened."""

import io
import json
import os
import shutil
import signal
import socket
import ssl
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from contextlib import redirect_stderr, redirect_stdout
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from unittest.mock import patch

from server import phone
from server.app import TOKEN


NAME = "mac.tail1234.ts.net"
CONNECTED = {"BackendState": "Running", "Self": {"DNSName": NAME + ".", "TailscaleIPs": ["127.0.0.1"]},
             "CertDomains": [NAME]}


class PhoneTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.data = Path(directory.name) / "data"

    def test_the_name_needs_a_connection_and_a_certificate(self):
        self.assertEqual(phone.own_name(CONNECTED), NAME)
        for change, word in (({"BackendState": "Stopped"}, "not connected"), ({"Self": None}, "not connected"),
                             ({"CertDomains": None}, "HTTPS Certificates"), ({"CertDomains": ["other.ts.net"]}, "HTTPS")):
            with self.subTest(change=change), self.assertRaises(phone.Problem) as caught:
                phone.own_name({**CONNECTED, **change})
            self.assertIn(word, str(caught.exception))

    def test_a_port_in_use_is_seen_wherever_it_is_kept(self):
        kept = {"TCP": {"443": {"HTTPS": True}}, "Web": {}}
        open_terminal = {"Foreground": {"session": {"TCP": {"8444": {"HTTPS": True}}}}}
        self.assertFalse(phone.serves({}, 8444))
        self.assertFalse(phone.serves(kept, 8444))
        self.assertTrue(phone.serves(kept, 443))
        self.assertTrue(phone.serves(open_terminal, 8444))

    def test_the_token_is_made_once_and_only_the_owner_reads_it(self):
        path = self.data / "phone-token"
        first = phone.kept_token(path)
        self.assertRegex(first, TOKEN)
        self.assertGreaterEqual(len(first), 43)
        path.chmod(0o644)
        self.assertEqual(phone.kept_token(path), first)
        self.assertEqual(path.stat().st_mode & 0o777, 0o600)
        path.unlink()
        self.assertNotEqual(phone.kept_token(path), first)

    def run_main(self, *arguments, replies=None, **patches):
        replies = {"status": CONNECTED, "serve": {}, **(replies or {})}
        out, err = io.StringIO(), io.StringIO()
        with patch.object(phone, "tailscale", side_effect=lambda command, *_: replies[command]), \
                patch.object(phone.subprocess, "Popen", **patches) as started, \
                redirect_stdout(out), redirect_stderr(err):
            code = phone.main(["--data-dir", str(self.data), *arguments])
        return code, out.getvalue(), err.getvalue(), started

    def test_nothing_starts_when_the_way_is_taken_or_closed(self):
        for replies, word in (({"serve": {"TCP": {"8444": {}}}}, "already uses port 8444"),
                              ({"status": {"BackendState": "NeedsLogin"}}, "not connected")):
            code, out, err, started = self.run_main(replies=replies)
            with self.subTest(word=word):
                self.assertEqual((code, out), (1, ""))
                self.assertIn(word, err)
                started.assert_not_called()

    def test_the_server_starts_behind_the_name_and_the_line_opens_it(self):
        class Child:
            """Runs until the launcher looks for the third time."""
            def __init__(self, command, **_options):
                self.command, self.looks = command, 0
                started.append(self)

            def poll(self):
                self.looks += 1
                return 0 if self.looks > 2 else None

        started = []
        with patch.object(phone, "answers", return_value=True), patch.object(phone.time, "sleep"), \
                patch.object(phone, "arrives", return_value=True) as arrives:
            code, out, err, _ = self.run_main("--provider", "mock", "--https-port", "8555", side_effect=Child)
        server, serve = started[0].command, started[1].command
        token = (self.data / "phone-token").read_text().strip()
        self.assertEqual(server[1:5], ["-m", "server.app", "--provider", "mock"])
        self.assertEqual(server[server.index("--allow-host") + 1], NAME)
        # Other people of this computer can read a command line: the token is only in its file.
        self.assertNotIn(token, " ".join(server + serve))
        self.assertEqual(serve, ["tailscale", "serve", "--https=8555", "http://127.0.0.1:8787"])
        self.assertIn(f"https://{NAME}:8555/#token={token}\n", out)
        # The own DNS of the computer is not asked: the name is called at its tailnet address.
        self.assertEqual(arrives.call_args.args[:3], (NAME, 8555, "127.0.0.1"))
        self.assertEqual(code, 1)
        self.assertIn("The server stopped.", err)

    @unittest.skipUnless(shutil.which("openssl"), "makes a certificate with openssl")
    def test_the_way_in_is_tried_by_the_name_and_without_the_token(self):
        folder = self.data.parent
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1", "-subj", f"/CN={NAME}",
                        "-keyout", folder / "key", "-out", folder / "certificate"], check=True, capture_output=True)
        calls, reply = [], {}

        class Route(BaseHTTPRequestHandler):
            def do_GET(self):
                calls.append((self.headers["Host"], self.headers["Authorization"]))
                body = json.dumps(reply["body"]).encode()
                self.send_response(reply["status"])
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *_):
                pass

        server = HTTPServer(("127.0.0.1", 0), Route)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(folder / "certificate", folder / "key")
        asked = []
        context.sni_callback = lambda _socket, name, _context: asked.append(name)
        server.socket = context.wrap_socket(server.socket, server_side=True)
        threading.Thread(target=server.serve_forever, args=(0.01,), daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        port = server.server_address[1]
        for status, body, opened in ((401, {"error": {"code": "unauthorized"}}, True),
                                     (403, {"error": {"code": "invalid_host"}}, False),
                                     (200, {"service": "another"}, False)):
            reply.update(status=status, body=body)
            with self.subTest(status=status):
                self.assertEqual(phone.arrives(NAME, port, "127.0.0.1", 5), opened)
        self.assertEqual((set(calls), set(asked)), ({(f"{NAME}:{port}", None)}, {NAME}))
        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            self.assertFalse(phone.arrives(NAME, probe.getsockname()[1], "127.0.0.1", 0.4))

    def test_closing_reaches_the_program_behind_a_script(self):
        # `tailscale` on a Mac is a shell script around the program that keeps the route.
        script = phone.start(["/bin/sh", "-c", "sleep 60; true"])
        time.sleep(0.2)
        phone.close(script)
        self.assertIsNotNone(script.poll())
        # For a moment the system still holds the dead program and says that it may not be signalled.
        for _ in range(100):
            try:
                os.killpg(script.pid, 0)
            except ProcessLookupError:
                break
            except PermissionError:
                pass
            time.sleep(0.02)
        else:
            self.fail("the program behind the script still runs")
        phone.close(script)

    def test_a_signal_to_the_launcher_closes_the_server_and_the_route(self):
        """The whole launcher with a real server; the script stands in for Tailscale."""
        tools = Path(self.data.parent) / "bin"
        tools.mkdir()
        script = tools / "tailscale"
        script.write_text("#!/bin/sh\ncase \"$1 $2\" in\n"
                          f"'status --json') echo '{json.dumps(CONNECTED)}';;\n"
                          "'serve status') echo '{}';;\n"
                          f"*) echo $$ > '{tools}/route'; sleep 60; true;;\nesac\n")
        script.chmod(0o755)
        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            port = probe.getsockname()[1]
        for number in (signal.SIGTERM, signal.SIGHUP):
            with self.subTest(signal=number):
                (tools / "route").unlink(missing_ok=True)
                launcher = subprocess.Popen(
                    [sys.executable, "-m", "server.phone", "--provider", "mock", "--port", str(port),
                     "--data-dir", str(self.data)],
                    cwd=Path(phone.__file__).resolve().parent.parent, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                    text=True, env={**os.environ, "PATH": f"{tools}:{os.environ['PATH']}", "CHEWY_SERVER_TOKEN": ""})
                deadline = time.monotonic() + 15
                while not ((tools / "route").exists() and (tools / "route").read_text().strip()):
                    self.assertLess(time.monotonic(), deadline, "the route was not opened")
                    time.sleep(0.05)
                route = int((tools / "route").read_text())
                token = (self.data / "phone-token").read_text().strip()
                self.assertTrue(phone.answers(f"http://127.0.0.1:{port}", token, 5))
                launcher.send_signal(number)
                _, errors = launcher.communicate(timeout=15)
                self.assertEqual((launcher.returncode, errors), (0, ""))
                with self.assertRaises(ProcessLookupError):
                    os.killpg(route, 0)
                self.assertFalse(phone.answers(f"http://127.0.0.1:{port}", token, 0.4))

    def test_the_real_server_opens_with_the_token_of_the_launcher(self):
        token = phone.kept_token(self.data / "phone-token")
        root = Path(phone.__file__).resolve().parent.parent
        server = subprocess.Popen(
            [sys.executable, "-m", "server.app", "--port", "0", "--data-dir", str(self.data), "--allow-host", NAME,
             "--token-file", str(self.data / "phone-token")],
            cwd=root, stdout=subprocess.PIPE, text=True, env={**os.environ, "CHEWY_SERVER_TOKEN": ""})
        self.addCleanup(server.stdout.close)
        self.addCleanup(server.wait, 5)
        self.addCleanup(server.terminate)
        address = server.stdout.readline().split()[3]
        self.assertTrue(phone.answers(address, token, 5))
        self.assertFalse(phone.answers(address, "not-the-token-of-it", 0.4))


if __name__ == "__main__":
    unittest.main()
