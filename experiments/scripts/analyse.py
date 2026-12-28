"""Summarise sync_log CSVs exported from the phone (tester screen) per configuration.

Every measured sync has a label such as ``E1-n500-c10-S2-4G-o0-r3``
(experiment, records, % changed, strategy, network, pull overlap, run).
Rows of the same configuration (all runs r1..rN) are grouped and reduced to
mean / median / min / max (range) / p95 of the sync time and the mean bytes sent and received.

    python3 experiments/scripts/analyse.py experiments/data/e1_data_volume.csv
    python3 experiments/scripts/analyse.py experiments/data/*.csv --name e1_e3

Writes ``experiments/results/<name>_summary.csv`` and ``<name>_summary.md``.
If matplotlib is installed it also draws, per experiment, sync time and bytes
against the varied factor (E1 records, E2 % changed, E3 network), one line per strategy.

Standard library only for the numbers, so it runs on any Python 3.
"""

import argparse
import csv
import math
import re
import statistics
import sys
from collections import OrderedDict
from pathlib import Path

LABEL = re.compile(
    r"^(?P<exp>E\d+|TEST)-n(?P<records>\d+)-(?:c(?P<changed>\d+)|k(?P<count>\d+))-(?P<strategy>S\d)"
    r"-(?P<network>[A-Za-z0-9]+)(?:-o(?P<overlap>\d+))?-r(?P<run>\d+)$"
)

# The order the networks appear on graphs: fastest to slowest.
NETWORK_ORDER = ["direct", "4G", "3G", "2G"]

# What each experiment varies, as (key in the config, axis title).
VARIED = {
    "E1": ("records", "Records on the phone"),
    "E2": ("changed", "Records changed (%)"),
    "E3": ("network", "Network profile"),
}

# Same colour for a strategy in every graph (and on the slides).
STRATEGY_COLORS = {"S1": "#9B2C48", "S2": "#E0A030", "S3": "#5E4E9A"}

SUMMARY_COLUMNS = [
    "experiment", "records", "changed_pct", "changed_count", "strategy", "network", "overlap", "runs",
    "failed", "time_mean_ms", "time_median_ms", "time_min_ms", "time_max_ms", "time_p95_ms", "time_sd_ms",
    "sent_mean_b", "received_mean_b", "total_mean_kb", "conflicts", "duplicates", "retries", "errors",
]


def parse_label(label):
    """Splits a run label into its parts, or returns None for unlabelled syncs."""
    m = LABEL.match((label or "").strip())
    if not m:
        return None
    d = m.groupdict()
    return {
        "experiment": d["exp"],
        "records": int(d["records"]),
        # c10 = 10 % of the records changed; k10 = exactly 10 records changed (E1).
        "changed": int(d["changed"]) if d["changed"] is not None else None,
        "changed_count": int(d["count"]) if d["count"] is not None else None,
        "strategy": d["strategy"],
        "network": d["network"],
        "overlap": int(d["overlap"]) if d["overlap"] is not None else None,
        "run": int(d["run"]),
    }


def p95(values):
    """95th percentile by the nearest-rank method.

    With 5 runs this is the slowest run; it is stated that way in the report.
    """
    ordered = sorted(values)
    rank = math.ceil(0.95 * len(ordered))
    return ordered[max(rank, 1) - 1]


def read_rows(paths):
    """Reads labelled rows from the CSV files; unlabelled syncs are counted and skipped."""
    rows, skipped = [], 0
    for path in paths:
        with open(path, newline="", encoding="utf-8") as f:
            for r in csv.DictReader(f):
                config = parse_label(r.get("run_label"))
                if config is None:
                    skipped += 1
                    continue
                config.update(
                    duration=int(r["duration_ms"]),
                    sent=int(r["bytes_sent"]),
                    received=int(r["bytes_received"]),
                    success=r["success"].strip() in ("1", "true", "True"),
                    conflicts=int(r.get("conflicts") or 0),
                    duplicates=int(r.get("duplicates") or 0),
                    retries=int(r.get("retries") or 0),
                    error=(r.get("error_code") or "").strip(),
                )
                rows.append(config)
    return rows, skipped


def network_rank(network):
    """Position of a network on graphs and in tables: fastest first, unknown names last."""
    return NETWORK_ORDER.index(network) if network in NETWORK_ORDER else len(NETWORK_ORDER)


def sort_key(s):
    """Table order: experiment, then the varied factor, then strategy.

    Re-runs are appended at the end of a CSV, so the order the rows first appear in is not
    a useful order for the report.
    """
    num = lambda v: -1 if v == "" else v
    return (s["experiment"], s["records"], num(s["changed_pct"]), num(s["changed_count"]),
            network_rank(s["network"]), num(s["overlap"]), s["strategy"])


def summarise(rows):
    """One summary row per configuration, sorted by experiment, varied factor and strategy.

    A configuration whose runs all failed keeps its row (runs = failed, no timing), and
    ``errors`` lists the error codes of its failed runs, so a failure is reported, not dropped.
    """
    groups = OrderedDict()
    for r in rows:
        key = (r["experiment"], r["records"], r["changed"], r["changed_count"], r["strategy"], r["network"], r["overlap"])
        groups.setdefault(key, []).append(r)

    out = []
    for (exp, records, changed, changed_count, strategy, network, overlap), runs in groups.items():
        ok = [r for r in runs if r["success"]]
        times = [r["duration"] for r in ok]
        row = {
            "experiment": exp, "records": records,
            "changed_pct": "" if changed is None else changed,
            "changed_count": "" if changed_count is None else changed_count,
            "strategy": strategy, "network": network,
            "overlap": "" if overlap is None else overlap,
            "runs": len(runs), "failed": len(runs) - len(ok),
            "conflicts": sum(r["conflicts"] for r in runs),
            "duplicates": sum(r["duplicates"] for r in runs),
            "retries": sum(r["retries"] for r in runs),
            "errors": ";".join(sorted({r["error"] for r in runs if not r["success"] and r["error"]})),
        }
        if times:
            sent = statistics.mean(r["sent"] for r in ok)
            received = statistics.mean(r["received"] for r in ok)
            row.update(
                time_mean_ms=round(statistics.mean(times)),
                time_median_ms=round(statistics.median(times)),
                time_min_ms=min(times),
                time_max_ms=max(times),
                time_p95_ms=p95(times),
                time_sd_ms=round(statistics.stdev(times)) if len(times) > 1 else 0,
                sent_mean_b=round(sent),
                received_mean_b=round(received),
                total_mean_kb=round((sent + received) / 1024, 1),
            )
        out.append(row)
    return sorted(out, key=sort_key)


def failure_text(s):
    """'all 5 failed (TIMEOUT)' for a configuration with no successful run."""
    reason = f' ({s["errors"].replace(";", ", ")})' if s["errors"] else ""
    return f'all {s["runs"]} failed{reason}'


def write_csv(summary, path):
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=SUMMARY_COLUMNS, restval="")
        w.writeheader()
        w.writerows(summary)


def write_markdown(summary, path):
    """A table that can be pasted into the report."""
    head = ["Exp", "Records", "Changed", "Strategy", "Network", "Runs",
            "Mean ms", "Median ms", "Range ms", "Sent KB", "Received KB", "Conflicts"]
    lines = ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)]
    for s in summary:
        kb = lambda b: "" if b == "" else f"{b / 1024:.1f}"
        lines.append("| " + " | ".join(str(v) for v in [
            s["experiment"], s["records"],
            f'{s["changed_count"]} records' if s["changed_count"] != "" else f'{s["changed_pct"]} %',
            s["strategy"], s["network"],
            f'{s["runs"] - s["failed"]}/{s["runs"]}',
            s.get("time_mean_ms", failure_text(s)), s.get("time_median_ms", ""),
            f'{s["time_min_ms"]}–{s["time_max_ms"]}' if "time_min_ms" in s else "",
            kb(s.get("sent_mean_b", "")), kb(s.get("received_mean_b", "")), s["conflicts"],
        ]) + " |")
    Path(path).write_text("\n".join(lines) + "\n", encoding="utf-8")


def x_value(row, key):
    return row["network"] if key == "network" else row["records" if key == "records" else "changed_pct"]


def plot(summary, out_dir, name):
    """Sync time and data per experiment, one line per strategy. Returns the files written."""
    try:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
    except ImportError:
        print("matplotlib is not installed: tables written, graphs skipped.")
        return []

    written = []
    for exp, (key, axis_title) in VARIED.items():
        rows = [s for s in summary if s["experiment"] == exp and "time_mean_ms" in s]
        # Configurations with no successful run have no point to draw; they are marked instead.
        failed = [s for s in summary if s["experiment"] == exp and "time_mean_ms" not in s]
        xs = {x_value(s, key) for s in rows + failed}
        if len(xs) < 2:
            continue  # nothing varies yet, so no line to draw
        if key == "network":
            order = sorted(xs, key=network_rank)
        else:
            order = sorted(xs)

        fig, (ax_t, ax_b) = plt.subplots(1, 2, figsize=(10, 4))
        for strategy in sorted({s["strategy"] for s in rows}):
            points = {x_value(s, key): s for s in rows if s["strategy"] == strategy}
            xs_s = [x for x in order if x in points]
            pos = [order.index(x) for x in xs_s] if key == "network" else xs_s
            medians = [points[x]["time_median_ms"] for x in xs_s]
            # Whiskers show the full range (min to max): with 5 runs that is
            # more honest than a standard deviation or a p95.
            below = [m - points[x]["time_min_ms"] for m, x in zip(medians, xs_s)]
            above = [points[x]["time_max_ms"] - m for m, x in zip(medians, xs_s)]
            color = STRATEGY_COLORS.get(strategy)
            ax_t.errorbar(pos, medians, yerr=[below, above],
                          marker="o", capsize=3, label=strategy, color=color)
            ax_b.plot(pos, [points[x]["total_mean_kb"] for x in xs_s], marker="o", label=strategy, color=color)

        # A failed configuration: an × at the top of both panels, in the strategy's colour,
        # with the reason, so the missing point reads as a result and not as a gap.
        # (x in data units, y as a fraction of the panel height.)
        if failed:
            for ax in (ax_t, ax_b):  # headroom so the mark never sits on a data point
                low, high = ax.get_ylim()
                ax.set_ylim(low, high + 0.3 * (high - low))
        for i, s in enumerate(failed):
            x = x_value(s, key)
            p = order.index(x) if key == "network" else x
            color = STRATEGY_COLORS.get(s["strategy"])
            for ax in (ax_t, ax_b):
                ax.plot([p], [0.93], marker="X", markersize=10, color=color,
                        transform=ax.get_xaxis_transform(), clip_on=False, linestyle="none")
                ax.annotate(f'{s["strategy"]}: {failure_text(s)}', (p, 0.93 - 0.08 * (i + 1)),
                            xycoords=ax.get_xaxis_transform(), ha="right", va="center",
                            fontsize=8, color=color)

        for ax, title in ((ax_t, "Sync time, median and range (ms)"), (ax_b, "Data sent + received (KB)")):
            ax.set_xlabel(axis_title)
            ax.set_title(title)
            ax.grid(alpha=0.3)
            if key == "network":
                ax.set_xticks(range(len(order)))
                ax.set_xticklabels(order)
            elif key == "records" and max(order) / max(min(order), 1) >= 50:
                ax.set_xscale("log")
        ax_t.legend(title="Strategy")
        fig.suptitle(f"{exp}: {axis_title.lower()}")
        fig.tight_layout()
        path = out_dir / f"{name}_{exp.lower()}.png"
        fig.savefig(path, dpi=150)
        plt.close(fig)
        written.append(path)
    return written


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("csv", nargs="+", type=Path, help="sync_log CSV files from the phone")
    parser.add_argument("--name", help="output file prefix (default: first CSV's name)")
    parser.add_argument("--out", type=Path,
                        default=Path(__file__).resolve().parent.parent / "results",
                        help="output folder (default: experiments/results)")
    args = parser.parse_args(argv)

    missing = [str(p) for p in args.csv if not p.is_file()]
    if missing:
        print("CSV not found: " + ", ".join(missing))
        print("Save the results on the phone's tester screen first (see experiments/README.md).")
        return 1

    rows, skipped = read_rows(args.csv)
    if not rows:
        print("No labelled runs found (labels look like E1-n500-c10-S2-4G-o0-r1).")
        return 1
    summary = summarise(rows)

    name = args.name or args.csv[0].stem
    args.out.mkdir(parents=True, exist_ok=True)
    write_csv(summary, args.out / f"{name}_summary.csv")
    write_markdown(summary, args.out / f"{name}_summary.md")
    graphs = plot(summary, args.out, name)

    print(f"{len(rows)} labelled syncs in {len(summary)} configurations "
          f"({skipped} unlabelled syncs skipped).")
    print((args.out / f"{name}_summary.md").read_text(encoding="utf-8"))
    for g in graphs:
        print("graph:", g)
    return 0


if __name__ == "__main__":
    sys.exit(main())
