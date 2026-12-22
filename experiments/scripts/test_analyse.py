"""Tests for analyse.py: label parsing, p95 and grouping (synthetic rows only).

    python3 -m unittest experiments/scripts/test_analyse.py -v
"""

import csv
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import analyse  # noqa: E402

HEADER = ["strategy", "started_at", "duration_ms", "record_count", "changed_count", "bytes_sent",
          "bytes_received", "network_profile", "success", "conflicts", "duplicates", "retries",
          "error_code", "run_label"]


def row(label, ms, sent=100, received=200, success=1, conflicts=0, error=""):
    return {"strategy": "S1", "started_at": "2026-12-03T00:00:00Z", "duration_ms": ms,
            "record_count": 0, "changed_count": 0, "bytes_sent": sent,
            "bytes_received": received, "network_profile": "4G", "success": success,
            "conflicts": conflicts, "duplicates": 0, "retries": 0, "error_code": error,
            "run_label": label}


class ParseLabelTest(unittest.TestCase):
    def test_label_with_overlap(self):
        c = analyse.parse_label("E1-n500-c10-S2-4G-o0-r3")
        self.assertEqual(c, {"experiment": "E1", "records": 500, "changed": 10, "changed_count": None,
                             "strategy": "S2", "network": "4G", "overlap": 0, "run": 3})

    def test_fixed_count_label(self):
        c = analyse.parse_label("E1-n5000-k10-S3-4G-o0-r2")
        self.assertEqual((c["records"], c["changed"], c["changed_count"]), (5000, None, 10))

    def test_older_label_without_overlap(self):
        c = analyse.parse_label("E1-n50-c10-S1-4G-r1")
        self.assertIsNone(c["overlap"])
        self.assertEqual(c["run"], 1)

    def test_unlabelled_sync_is_ignored(self):
        self.assertIsNone(analyse.parse_label(""))
        self.assertIsNone(analyse.parse_label(None))
        self.assertIsNone(analyse.parse_label("hello"))


class P95Test(unittest.TestCase):
    def test_five_runs_gives_the_slowest(self):
        self.assertEqual(analyse.p95([5, 1, 4, 2, 3]), 5)

    def test_twenty_runs_gives_the_nineteenth(self):
        self.assertEqual(analyse.p95(list(range(1, 21))), 19)


class SummariseTest(unittest.TestCase):
    def write(self, rows):
        f = tempfile.NamedTemporaryFile("w", suffix=".csv", delete=False, newline="")
        w = csv.DictWriter(f, fieldnames=HEADER)
        w.writeheader()
        w.writerows(rows)
        f.close()
        self.addCleanup(Path(f.name).unlink)
        return Path(f.name)

    def test_groups_runs_and_skips_failures_in_timing(self):
        path = self.write([
            row("", 999),  # an unlabelled sync between runs
            row("E1-n50-c10-S1-4G-o0-r1", 100, sent=1000),
            row("E1-n50-c10-S1-4G-o0-r2", 300, sent=3000),
            row("E1-n50-c10-S1-4G-o0-r3", 5000, success=0),  # failed: counted, not timed
            row("E1-n50-c10-S2-4G-o0-r1", 50, conflicts=2),
        ])
        rows, skipped = analyse.read_rows([path])
        self.assertEqual(skipped, 1)
        s1, s2 = analyse.summarise(rows)

        self.assertEqual((s1["strategy"], s1["runs"], s1["failed"]), ("S1", 3, 1))
        self.assertEqual(s1["time_mean_ms"], 200)
        self.assertEqual(s1["time_median_ms"], 200)
        self.assertEqual(s1["time_p95_ms"], 300)
        self.assertEqual((s1["time_min_ms"], s1["time_max_ms"]), (100, 300))
        self.assertEqual(s1["sent_mean_b"], 2000)
        self.assertEqual(s2["conflicts"], 2)
        self.assertEqual(s2["time_sd_ms"], 0)  # one run: no spread

    def test_configuration_where_every_run_failed_is_kept_with_its_error(self):
        path = self.write([
            row("E1-n5000-c10-S1-4G-o0-r1", 250000, success=0, error="TIMEOUT"),
            row("E1-n5000-c10-S1-4G-o0-r2", 300000, success=0, error="TIMEOUT"),
        ])
        rows, _ = analyse.read_rows([path])
        (s1,) = analyse.summarise(rows)
        self.assertEqual((s1["runs"], s1["failed"], s1["errors"]), (2, 2, "TIMEOUT"))
        self.assertNotIn("time_mean_ms", s1)  # no timing from failed runs
        self.assertEqual(analyse.failure_text(s1), "all 2 failed (TIMEOUT)")

    def test_rows_sorted_by_factor_then_strategy_whatever_the_csv_order(self):
        path = self.write([
            row("E3-n1000-c10-S2-2G-o0-r1", 1),  # re-runs appended at the end of the CSV
            row("E3-n1000-c10-S1-3G-o0-r1", 1),
            row("E3-n1000-c10-S2-4G-o0-r1", 1),
            row("E3-n1000-c10-S1-4G-o0-r1", 1),
        ])
        rows, _ = analyse.read_rows([path])
        order = [(s["network"], s["strategy"]) for s in analyse.summarise(rows)]
        self.assertEqual(order, [("4G", "S1"), ("4G", "S2"), ("3G", "S1"), ("2G", "S2")])

    def test_failed_configuration_is_shown_in_the_markdown_table(self):
        path = self.write([
            row("E1-n50-c10-S1-4G-o0-r1", 100),
            row("E1-n5000-c10-S1-4G-o0-r1", 250000, success=0, error="TIMEOUT"),
        ])
        with tempfile.TemporaryDirectory() as out:
            self.assertEqual(analyse.main([str(path), "--name", "t", "--out", out]), 0)
            self.assertIn("| 0/1 | all 1 failed (TIMEOUT) |", (Path(out) / "t_summary.md").read_text())

    def test_missing_file_gives_a_message_not_a_crash(self):
        with tempfile.TemporaryDirectory() as out:
            self.assertEqual(analyse.main(["no_such_file.csv", "--out", out]), 1)

    def test_writes_summary_files(self):
        path = self.write([row("E2-n1000-c1-S3-4G-o0-r1", 120)])
        with tempfile.TemporaryDirectory() as out:
            code = analyse.main([str(path), "--name", "t", "--out", out])
            self.assertEqual(code, 0)
            self.assertTrue((Path(out) / "t_summary.csv").exists())
            self.assertIn("| E2 | 1000 | 1 % | S3 | 4G | 1/1 | 120 |",
                          (Path(out) / "t_summary.md").read_text())


if __name__ == "__main__":
    unittest.main()
