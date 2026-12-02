#!/usr/bin/env python3
"""Persistence helper for the Downlogger KDE Plasma widget."""

import argparse
import base64
import json
import os
import sys
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple


DEFAULT_LOG_PATH = "~/.local/share/downlogger/entries.jsonl"


def resolve_log_path(raw_path: Optional[str]) -> Path:
    """Resolve the user-configured JSONL log path."""
    candidate = (raw_path or "").strip() or DEFAULT_LOG_PATH
    return Path(os.path.expandvars(os.path.expanduser(candidate))).resolve()


def decode_b64_json(payload_b64: str) -> Dict[str, Any]:
    """Decode a Base64-encoded UTF-8 JSON object."""
    raw_bytes = base64.b64decode(payload_b64.encode("ascii"))
    data = json.loads(raw_bytes.decode("utf-8"))
    if not isinstance(data, dict):
        raise ValueError("Payload must decode to a JSON object")
    return data


def format_checkbox(raw: Any, fallback_label: str) -> Dict[str, Any]:
    """Normalize a checkbox payload into {label, checked}."""
    if not isinstance(raw, dict):
        return {"label": fallback_label, "checked": False}
    label = str(raw.get("label") or fallback_label).strip() or fallback_label
    checked = bool(raw.get("checked", False))
    return {"label": label, "checked": checked}


def read_summary(log_path: Path, limit: int = 5) -> Tuple[int, List[Dict[str, Any]]]:
    """Return (today_count, recent_entries_newest_first) from a JSONL log file."""
    if not log_path.exists():
        return 0, []

    today_local = datetime.now().astimezone().date()
    today_count = 0
    entries: List[Dict[str, Any]] = []

    with log_path.open("r", encoding="utf-8") as fh:
        for line in fh:
            stripped = line.strip()
            if not stripped:
                continue
            try:
                obj = json.loads(stripped)
            except json.JSONDecodeError:
                continue
            if not isinstance(obj, dict):
                continue

            entries.append(obj)
            ts_str = obj.get("timestamp")
            if isinstance(ts_str, str):
                try:
                    dt = datetime.fromisoformat(ts_str)
                    if dt.tzinfo is None:
                        dt = dt.replace(tzinfo=datetime.now().astimezone().tzinfo)
                    if dt.astimezone().date() == today_local:
                        today_count += 1
                except ValueError:
                    pass

    if limit <= 0:
        recent: List[Dict[str, Any]] = []
    else:
        recent = list(reversed(entries[-limit:]))
    return today_count, recent


def append_entry(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Append a single negative-mood entry to the JSONL file and return updated summary."""
    log_path = resolve_log_path(payload.get("logFile"))
    log_path.parent.mkdir(parents=True, exist_ok=True)

    now = datetime.now().astimezone()
    note_raw = payload.get("note", "")
    note = "" if note_raw is None else str(note_raw)

    entry = {
        "timestamp": now.isoformat(timespec="seconds"),
        "mood": "negative",
        "checkbox1": format_checkbox(payload.get("checkbox1"), "Mental"),
        "checkbox2": format_checkbox(payload.get("checkbox2"), "Inebriated"),
        "note": note,
    }

    line = json.dumps(entry, ensure_ascii=False) + "\n"
    with log_path.open("a", encoding="utf-8") as fh:
        fh.write(line)
        fh.flush()
        os.fsync(fh.fileno())

    limit = int(payload.get("recentCount", 5))
    today_count, recent = read_summary(log_path, limit=limit)
    return {
        "ok": True,
        "entry": entry,
        "todayCount": today_count,
        "recent": recent,
        "path": str(log_path),
    }


def summarize_entries(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Read summary and recent entries for the widget."""
    log_path = resolve_log_path(payload.get("logFile"))
    limit = int(payload.get("recentCount", 5))
    today_count, recent = read_summary(log_path, limit=limit)
    return {
        "ok": True,
        "todayCount": today_count,
        "recent": recent,
        "path": str(log_path),
    }


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Downlogger JSONL storage helper")
    subparsers = parser.add_subparsers(dest="command", required=True)

    for cmd in ("append", "summary"):
        sub = subparsers.add_parser(cmd)
        sub.add_argument(
            "--payload-b64",
            required=True,
            help="Base64-encoded UTF-8 JSON payload",
        )

    args = parser.parse_args(argv)
    try:
        payload = decode_b64_json(args.payload_b64)
        if args.command == "append":
            result = append_entry(payload)
        else:
            result = summarize_entries(payload)
    except Exception as exc:  # pragma: no cover - surfaced as structured JSON error
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False))
        return 1

    print(json.dumps(result, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
