"""Opens the analysis server to the owner's phone: python3.11 -m server.phone

The server goes on listening on this computer only. Tailscale Serve carries calls to it
from the devices of the same tailnet over HTTPS, and every call has to bring the token.
The printed line is what a Debug build of the app asks for in "Analysis server" («Сервер разбора»).
"""

import argparse
import http.client
import json
import os
import secrets
import shutil
import signal
import socket
import ssl
import subprocess
import sys
import time
from pathlib import Path
from urllib.error import URLError
from urllib.request import ProxyHandler, Request, build_opener

from .app import TIMEOUT, add_guards, positive_seconds


class Problem(Exception):
    """Something the owner can fix; the text says what."""


def tailscale(*command):
    try:
        done = subprocess.run(["tailscale", *command], capture_output=True, text=True, timeout=10, check=True)
        return json.loads(done.stdout)
    except FileNotFoundError:
        raise Problem("Tailscale is not installed on this computer.") from None
    except (subprocess.SubprocessError, ValueError):
        raise Problem("Tailscale does not answer. Open the Tailscale app and sign in.") from None


def own_name(status):
    """The name of this computer in its tailnet, if it may have a certificate for it."""
    name = str((status.get("Self") or {}).get("DNSName") or "").rstrip(".").lower()
    if status.get("BackendState") != "Running" or not name:
        raise Problem("Tailscale is not connected. Open the Tailscale app and sign in.")
    if name not in [str(domain).lower() for domain in status.get("CertDomains") or []]:
        raise Problem("HTTPS certificates are off for this tailnet. Turn them on in the Tailscale admin "
                      "console: DNS, HTTPS Certificates.")
    return name


def serves(config, port):
    """Whether Tailscale Serve already uses this port, in the kept configuration or in an open terminal."""
    if type(config) is not dict:
        return False
    return str(port) in (config.get("TCP") or {}) or any(serves(part, port) for part in config.values())


def kept_token(path):
    """The same word for every launch, so the phone is connected once. Deleting the file makes a new one."""
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    try:
        with open(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as file:
            file.write(secrets.token_urlsafe(32) + "\n")
    except FileExistsError:
        path.chmod(0o600)
    return path.read_text().strip()


def answers(address, token, seconds, alive=lambda: True):
    """Waits until the server greets a caller with the token at this address."""
    opener = build_opener(ProxyHandler({}))
    request = Request(address + "/health", headers={"Authorization": "Bearer " + token})
    deadline = time.monotonic() + seconds
    while alive() and time.monotonic() < deadline:
        try:
            with opener.open(request, timeout=min(15, seconds)) as response:
                return json.load(response).get("service") == "chewy-local"
        except (URLError, OSError, ValueError):
            time.sleep(0.3)
    return False


def arrives(name, port, address, seconds, alive=lambda: True):
    """Waits until a call to the name of this computer comes through Tailscale to the server.

    The name is called at the tailnet address of this computer: the DNS of the computer itself may
    not know it, while the phone asks Tailscale. A server that asks for the token is ours, so the
    token itself is not sent, and nothing depends on the certificates this Python knows."""
    context = ssl.create_default_context()
    context.check_hostname, context.verify_mode = False, ssl.CERT_NONE
    deadline = time.monotonic() + seconds
    while alive() and time.monotonic() < deadline:
        connection = http.client.HTTPSConnection(name, port)
        try:
            plain = socket.create_connection((address, port), timeout=min(15, seconds))
            connection.sock = plain
            connection.sock = context.wrap_socket(plain, server_hostname=name)
            connection.request("GET", "/health")
            answer = connection.getresponse()
            return answer.status == 401 and json.load(answer)["error"]["code"] == "unauthorized"
        except (OSError, http.client.HTTPException, ValueError, KeyError, TypeError):
            time.sleep(0.3)
        finally:
            connection.close()
    return False


def start(command, **options):
    """Starts a child in a group of its own: Ctrl+C reaches this program alone, and a signal to the
    group reaches what the child runs, such as the program behind the `tailscale` shell script."""
    return subprocess.Popen(command, process_group=0, **options)


def close(child, sudo=False):
    """Asks with SIGTERM: a program started in the background of a shell script ignores SIGINT."""
    if child.poll() is not None:
        return
    try:
        if sudo:
            # The owner may not signal a program of root; `sudo` hands the signal on to what it runs.
            subprocess.run(["sudo", "-n", "kill", "-TERM", str(child.pid)], timeout=5, check=False)
        else:
            os.killpg(child.pid, signal.SIGTERM)
        child.wait(timeout=5)
    except (OSError, subprocess.TimeoutExpired):
        print(f"Process {child.pid} did not stop by itself.", file=sys.stderr)


def port_number(text):
    if not text.isdigit() or not 1023 < int(text) < 65536:
        raise argparse.ArgumentTypeError("must be a port from 1024 to 65535")
    return int(text)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--port", type=port_number, default=8787, help="local port of the server")
    parser.add_argument("--https-port", type=port_number, default=8444, help="port the phone uses")
    parser.add_argument("--provider", choices=list(TIMEOUT), default="ollama")
    parser.add_argument("--model")
    parser.add_argument("--timeout", type=positive_seconds)
    parser.add_argument("--data-dir", type=Path, default=Path(__file__).resolve().parent / ".data")
    parser.add_argument("--copy", action="store_true",
                        help="put the line on the clipboard: an iPhone nearby with the same Apple Account can paste it")
    parser.add_argument("--sudo", action="store_true", help="run `tailscale serve` with sudo, if it asks for that")
    add_guards(parser)
    args = parser.parse_args(argv)
    server = serve = None

    def stop(_signum, _frame):
        raise KeyboardInterrupt
    try:
        # A closed terminal must not leave the way in open.
        for number in (signal.SIGTERM, signal.SIGHUP):
            signal.signal(number, stop)
        status = tailscale("status", "--json")
        name = own_name(status)
        if serves(tailscale("serve", "status", "--json"), args.https_port):
            raise Problem(f"Tailscale Serve already uses port {args.https_port}. Choose another --https-port; "
                          "the existing route was not changed.")
        token_file = args.data_dir / "phone-token"
        token = kept_token(token_file)
        command = [sys.executable, "-m", "server.app", "--provider", args.provider, "--port", str(args.port),
                   "--data-dir", str(args.data_dir), "--allow-host", name, "--token-file", str(token_file),
                   "--daily-limit", str(args.daily_limit), "--daily-total", str(args.daily_total),
                   "--keep-days", str(args.keep_days)]
        for option in ("model", "timeout"):
            if getattr(args, option) is not None:
                command += ["--" + option, str(getattr(args, option))]
        # The server says itself what stops it from starting.
        server = start(command, cwd=Path(__file__).resolve().parent.parent)
        if not answers(f"http://127.0.0.1:{args.port}", token, 20, lambda: server.poll() is None):
            raise Problem("The server did not start.")
        route = (["sudo", "-n"] if args.sudo else []) + [
            "tailscale", "serve", f"--https={args.https_port}", f"http://127.0.0.1:{args.port}"]
        serve = start(route, stdout=subprocess.DEVNULL)
        if shutil.which("caffeinate"):
            # On power, the computer stays awake while the phone may call. Ends with this program.
            subprocess.Popen(["caffeinate", "-s", "-w", str(os.getpid())])
        address = f"https://{name}:{args.https_port}"
        here = (status["Self"].get("TailscaleIPs") or [name])[0]
        # The first certificate takes a while.
        if not arrives(name, args.https_port, here, 60, lambda: serve.poll() is None):
            if serve.poll() is not None:
                raise Problem("`tailscale serve` stopped. If it asked for root, sign in to sudo first (sudo -v) "
                              "and add --sudo.")
            print("The address does not answer from this computer yet. The phone may still reach it.", flush=True)
        line = f"{address}/#token={token}"
        if args.copy and shutil.which("pbcopy"):
            subprocess.run(["pbcopy"], input=line, text=True, check=False)
        print("\nLine for the app (camp title > Analysis server). It is a key: do not share it.\n"
              f"\n  {line}\n\n"
              "The phone needs Tailscale turned on. Keep this terminal open; Ctrl+C closes the way in.", flush=True)
        while server.poll() is None and serve.poll() is None:
            time.sleep(0.5)
        raise Problem("The server stopped." if server.poll() is not None else "`tailscale serve` stopped.")
    except Problem as problem:
        print(f"Phone access is not open: {problem}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        return 0
    finally:
        # The way in closes before the server behind it, however often Ctrl+C is pressed.
        before = signal.signal(signal.SIGINT, signal.SIG_IGN)
        if serve:
            close(serve, args.sudo)
        if server:
            close(server)
        signal.signal(signal.SIGINT, before)


if __name__ == "__main__":
    sys.exit(main())
