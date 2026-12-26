#!/usr/bin/env python3
"""Print the usage limits of Claude Code and ChatGPT (Codex) subscriptions as one JSON object.

Usage: fetch.py [claude] [codex] [--codex-path PATH]     (no service named: both)

The sign-ins of the CLIs themselves are used. The Claude token is deliberately never refreshed
here: its refresh token is single-use, so refreshing it behind Claude Code's back could sign out
open sessions. When a source does not answer, the last good data comes from the cache, with the
reason in "error".
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

HOME = Path.home()
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "plasma-ailimits.json"
CLAUDE_CONFIG = Path(os.environ.get("CLAUDE_CONFIG_DIR") or HOME / ".claude")
# Plasma does not always inherit the PATH of your shell.
CODEX_FOLDERS = (".local/bin", ".bun/bin", ".npm-global/bin", ".volta/bin", ".cargo/bin")
TIMEOUT = 20


class FetchError(Exception):
    pass


def window(minutes, percent, resets_at, name=None):
    return {"minutes": minutes, "percent": percent, "resetsAt": resets_at, "name": name}


def claude():
    try:
        oauth = json.loads((CLAUDE_CONFIG / ".credentials.json").read_text())["claudeAiOauth"]
    except (OSError, ValueError, KeyError):
        raise FetchError("not signed in to Claude Code")
    if oauth["expiresAt"] / 1000 <= time.time():
        raise FetchError("token expired, start Claude Code to renew it")
    request = urllib.request.Request(
        "https://api.anthropic.com/api/oauth/usage",
        headers={
            "Authorization": "Bearer " + oauth["accessToken"],
            "anthropic-beta": "oauth-2025-04-20",
            "User-Agent": "ai-limits-widget/1.0",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
            data = json.load(response)
    except urllib.error.HTTPError as e:
        raise FetchError(f"server answered HTTP {e.code}")
    except (OSError, ValueError):
        raise FetchError("cannot reach the server")

    def epoch(iso):
        return datetime.fromisoformat(iso).timestamp() if iso else None

    windows = [
        window(minutes, data[key]["utilization"], epoch(data[key].get("resets_at")))
        for key, minutes in (("five_hour", 300), ("seven_day", 10080))
        if data.get(key) and data[key].get("utilization") is not None
    ]
    scoped = [
        window(10080, limit["percent"], epoch(limit.get("resets_at")),
               ((limit.get("scope") or {}).get("model") or {}).get("display_name") or "separate limit")
        for limit in data.get("limits") or []
        if limit.get("kind") == "weekly_scoped"
    ]
    return {"plan": oauth.get("subscriptionType"), "windows": windows, "scoped": scoped}


def find_codex(path):
    if path:
        return shutil.which(os.path.expanduser(path))
    folders = [os.environ.get("PATH", os.defpath), *(str(HOME / f) for f in CODEX_FOLDERS)]
    return shutil.which("codex", path=os.pathsep.join(folders))


def codex(path=None):
    binary = find_codex(path)
    if not binary:
        raise FetchError("codex not found")
    # Installed with npm, codex is a Node script, and node usually sits in the same folder.
    env = {**os.environ, "PATH": os.pathsep.join((os.path.dirname(binary), os.environ.get("PATH", os.defpath)))}
    process = subprocess.Popen(
        [binary, "app-server"], text=True, cwd=HOME, env=env,
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
    )
    watchdog = threading.Timer(TIMEOUT, process.kill)
    watchdog.start()
    result = None
    try:
        for message in (
            {"id": 1, "method": "initialize",
             "params": {"clientInfo": {"name": "ai-limits-widget", "version": "1.0"}}},
            {"method": "initialized"},
            {"id": 2, "method": "account/rateLimits/read"},
        ):
            process.stdin.write(json.dumps(message) + "\n")
        process.stdin.flush()
        for line in process.stdout:
            reply = json.loads(line)
            if reply.get("id") == 2:
                if "error" in reply:
                    raise FetchError("Codex: " + str(reply["error"].get("message"))[:120])
                result = reply["result"]
                break
    except (OSError, ValueError):
        pass
    finally:
        watchdog.cancel()
        process.kill()
        process.wait()
    if result is None:
        raise FetchError("Codex did not answer")

    def windows(limits, name=None):
        found = [limits.get("primary"), limits.get("secondary")]
        return sorted(
            (window(w["windowDurationMins"], w["usedPercent"], w.get("resetsAt"), name)
             for w in found if w and w.get("windowDurationMins")),
            key=lambda w: w["minutes"],
        )

    main = result["rateLimits"]
    scoped = [
        w
        for limit_id, limits in (result.get("rateLimitsByLimitId") or {}).items()
        if limit_id != main.get("limitId")
        for w in windows(limits, limits.get("limitName") or limit_id)
    ]
    return {"plan": main.get("planType"), "windows": windows(main), "scoped": scoped}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("services", nargs="*", metavar="claude|codex")
    parser.add_argument("--codex-path")
    args = parser.parse_args()
    sources = {"claude": claude, "codex": lambda: codex(args.codex_path)}
    services = args.services or list(sources)
    if unknown := set(services) - set(sources):
        parser.error("unknown service: " + ", ".join(sorted(unknown)))

    try:
        cache = json.loads(CACHE.read_text())
    except (OSError, ValueError):
        cache = {}
    output = {}

    def collect(key):
        try:
            output[key] = {**sources[key](), "fetchedAt": time.time(), "error": None}
        except Exception as e:
            print(f"{key}: {e!r}", file=sys.stderr)
            message = str(e) if isinstance(e, FetchError) else "unexpected answer"
            empty = {"plan": None, "windows": [], "scoped": [], "fetchedAt": None}
            output[key] = {**empty, **cache.get(key, {}), "error": message}

    threads = [threading.Thread(target=collect, args=(key,)) for key in services]
    for t in threads:
        t.start()
    for t in threads:
        t.join()

    print(json.dumps(output))
    CACHE.parent.mkdir(parents=True, exist_ok=True)
    temporary = CACHE.with_suffix(f".{os.getpid()}.tmp")
    temporary.write_text(json.dumps({**cache, **output}))
    temporary.replace(CACHE)


if __name__ == "__main__":
    main()
