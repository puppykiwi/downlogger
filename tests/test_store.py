import base64
import io
import json
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from datetime import datetime, timedelta
from pathlib import Path

SCRIPTS_DIR = Path(__file__).resolve().parent.parent / "contents" / "scripts"
sys.path.insert(0, str(SCRIPTS_DIR))

import store  # noqa: E402


def b64_payload(obj: dict) -> str:
    return base64.b64encode(json.dumps(obj, ensure_ascii=False).encode("utf-8")).decode("ascii")


class StoreTestCase(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = tempfile.TemporaryDirectory()
        self.log_path = Path(self.tmp_dir.name) / "nested" / "entries.jsonl"

    def tearDown(self) -> None:
        self.tmp_dir.cleanup()

    def test_append_allows_empty_note_and_creates_directory(self) -> None:
        res = store.append_entry(
            {
                "logFile": str(self.log_path),
                "recentCount": 5,
                "checkbox1": {"label": "Mental", "checked": True},
                "checkbox2": {"label": "Inebriated", "checked": False},
                "note": "",
            }
        )
        self.assertTrue(res["ok"])
        self.assertTrue(self.log_path.exists())
        self.assertEqual(res["todayCount"], 1)
        self.assertEqual(res["entry"]["mood"], "negative")
        self.assertEqual(res["entry"]["checkbox1"], {"label": "Mental", "checked": True})
        self.assertEqual(res["entry"]["checkbox2"], {"label": "Inebriated", "checked": False})
        self.assertEqual(res["entry"]["note"], "")

    def test_multiline_unicode_and_recent_order(self) -> None:
        note1 = "First line\nSecond line with \"quotes\" and 'apostrophes' 😔"
        note2 = "Later entry"

        store.append_entry(
            {
                "logFile": str(self.log_path),
                "recentCount": 5,
                "checkbox1": {"label": "Mental", "checked": False},
                "checkbox2": {"label": "Inebriated", "checked": True},
                "note": note1,
            }
        )
        res2 = store.append_entry(
            {
                "logFile": str(self.log_path),
                "recentCount": 5,
                "checkbox1": {"label": "Mental", "checked": True},
                "checkbox2": {"label": "Inebriated", "checked": True},
                "note": note2,
            }
        )

        self.assertEqual(res2["todayCount"], 2)
        self.assertEqual(len(res2["recent"]), 2)
        self.assertEqual(res2["recent"][0]["note"], note2)
        self.assertEqual(res2["recent"][1]["note"], note1)

    def test_summary_counts_only_today_and_ignores_corrupt_lines(self) -> None:
        yesterday = (datetime.now().astimezone() - timedelta(days=1)).isoformat(timespec="seconds")
        today = datetime.now().astimezone().isoformat(timespec="seconds")

        self.log_path.parent.mkdir(parents=True, exist_ok=True)
        lines = [
            json.dumps({"timestamp": yesterday, "mood": "negative", "note": "yesterday"}),
            "not-json-at-all",
            "",
            json.dumps({"timestamp": today, "mood": "negative", "note": "today-1"}),
            json.dumps({"timestamp": today, "mood": "negative", "note": "today-2"}),
        ]
        self.log_path.write_text("\n".join(lines) + "\n", encoding="utf-8")

        summary = store.summarize_entries({"logFile": str(self.log_path), "recentCount": 2})
        self.assertTrue(summary["ok"])
        self.assertEqual(summary["todayCount"], 2)
        self.assertEqual([e["note"] for e in summary["recent"]], ["today-2", "today-1"])

    def test_cli_append_and_summary_roundtrip(self) -> None:
        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = store.main(
                [
                    "append",
                    "--payload-b64",
                    b64_payload(
                        {
                            "logFile": str(self.log_path),
                            "checkbox1": {"label": "Mental", "checked": True},
                            "checkbox2": {"label": "Inebriated", "checked": False},
                            "note": "line A\nline B",
                        }
                    ),
                ]
            )
        self.assertEqual(rc, 0)
        parsed = json.loads(buf.getvalue())
        self.assertTrue(parsed["ok"])
        self.assertEqual(parsed["entry"]["note"], "line A\nline B")

        buf2 = io.StringIO()
        with redirect_stdout(buf2):
            rc2 = store.main(
                [
                    "summary",
                    "--payload-b64",
                    b64_payload({"logFile": str(self.log_path), "recentCount": 5}),
                ]
            )
        self.assertEqual(rc2, 0)
        parsed2 = json.loads(buf2.getvalue())
        self.assertEqual(parsed2["todayCount"], 1)

    def test_cli_invalid_base64_returns_error_json(self) -> None:
        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = store.main(["summary", "--payload-b64", "%%%invalid%%%" ])
        self.assertEqual(rc, 1)
        parsed = json.loads(buf.getvalue())
        self.assertFalse(parsed["ok"])
        self.assertIn("error", parsed)


if __name__ == "__main__":
    unittest.main()
