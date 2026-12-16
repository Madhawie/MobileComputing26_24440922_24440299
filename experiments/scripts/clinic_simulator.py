#!/usr/bin/env python3
"""Second device for experiment E5 (concurrent edits): the PHNS / supervisor at the clinic.

The PHM's phone (emulator) edits records while offline. This script plays the clinic,
which edits the SAME records on the server in the meantime. When the phone syncs, the
server sees two edits of one record:
    S1 / S2  -> last upload wins, one edit is silently lost
    S3       -> conflict detected; merged (different fields) or flagged (same field)

Steps:
    1. sign in as the dev supervisor (+94700000004, code 000000)
    2. pull everything in the MOH division
    3. pick N records of one type (same --seed = same records) and change one field
    4. push those edits with the chosen strategy, in batches of 200
    5. print a summary (and optionally append it to a CSV for pandas)

Example (server on port 5000, phone already pulled the data):
    python3 experiments/scripts/clinic_simulator.py --count 50 --strategy S3 \\
        --entity growthMeasurement --field weightKg --csv experiments/data/e5_clinic.csv

Two-device mode for E5 (--pair): the script plays BOTH devices, so exactly N records conflict.
    1. the PHM (+94700000002) and the clinic both pull: they hold the same version v of N records
    2. the clinic edits --field of those records and pushes (server now at v + 1)
    3. the PHM pushes stale changes of the same records, still based on v:
         diff   -> a different field        (S3 should merge, nothing lost)
         same   -> the same field, new value (S3 keeps the newer, flags the other)
         delete -> deletes the record        (S3 keeps the clinic's update, flags it)
    4. both pull the result and the script counts, per record, which edit survived.
A "silent overwrite" is an edit that is no longer in the active record while no conflict was
raised. (The server writes every version to record_history under all strategies, so the old value
is not erased; the point is that nobody is told.) "Merge time" is the server's own processing time
for the PHM's push (X-Server-Time-Ms header), so network time is not included.
    python3 experiments/scripts/clinic_simulator.py --pair same --count 50 --strategy S3 \\
        --entity growthMeasurement --field weightKg --run-id E5-50-S3-same-r1 \\
        --csv experiments/data/e5_pairs.csv

Python standard library only. Synthetic data only.
"""
import argparse
import csv
import json
import os
import random
import sys
import time
import uuid
from collections import Counter
from typing import Any, Dict, Iterable, List, Optional

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from littlebloom_client import SUPERVISOR_PHONE, ApiError, Client, utc_now_iso  # noqa: E402

MAX_PUSH = 200  # api.md section 4
DEVICE_ID = "emu-phns-01"
PHM_DEVICE_ID = "sim-phm-01"
PHM_PHONE = "+94700000002"  # dev seed: PHM East, area glg-east

# Fields the clinic may change, per record type, and how to change them.
EDITABLE = {
    "growthMeasurement": ["weightKg", "heightCm", "notes"],
    "maternalVisit": ["weightKg", "bpSystolic", "notes"],
    "child": ["name", "chdrNumber"],
    "mother": ["address", "gestationWeeks"],
    "vaccination": ["batchNo"],
}


def edit_value(field: str, old: Any, rng: random.Random, n: int) -> Any:
    """A new, still-valid value for `field` that is different from `old`."""
    if field in ("weightKg", "heightCm"):
        base = float(old) if isinstance(old, (int, float)) else 10.0
        return round(base + rng.choice([-1, 1]) * rng.uniform(0.1, 0.5), 1)
    if field == "bpSystolic":
        return int(old) + 2 if isinstance(old, int) and old < 200 else 120
    if field == "gestationWeeks":
        return int(old) + 1 if isinstance(old, int) and old < 42 else 20
    if field == "chdrNumber":
        return f"CHDR-CLINIC-{n:05d}"
    return f"Clinic edit {n}"  # notes, name, address, batchNo


def build_change(record: Dict[str, Any], entity: str, field: str, rng: random.Random, n: int,
                 now_iso: str, device_id: str = DEVICE_ID) -> Dict[str, Any]:
    """One outbox change editing `field`, based on the version the clinic just pulled."""
    data = dict(record)
    data[field] = edit_value(field, record.get(field), rng, n)
    data["updatedAt"] = now_iso
    data["deviceId"] = device_id
    return {
        "operationId": str(uuid.uuid4()),
        "entity": entity,
        "op": "upsert",
        "recordId": record["id"],
        "baseVersion": record["version"],
        "changedFields": [field],
        "data": data,
    }


def pick_records(changes: Iterable, entity: str, count: int, seed: int) -> List[Dict[str, Any]]:
    """`count` live records of `entity`, chosen the same way for the same seed."""
    records = sorted((r for e, r in changes if e == entity and not r.get("deleted")), key=lambda r: r["id"])
    if count > len(records):
        raise ValueError(f"only {len(records)} {entity} records on the server, asked for {count}")
    return random.Random(seed).sample(records, count)


def batches(items: List[Any], size: int = MAX_PUSH) -> Iterable[List[Any]]:
    for start in range(0, len(items), size):
        yield items[start:start + size]


def summarize(results: List[Dict[str, Any]]) -> Dict[str, int]:
    counts = Counter(r["status"] for r in results)
    return {s: counts.get(s, 0) for s in ("applied", "duplicate", "conflictMerged", "conflictFlagged", "rejected")}


def other_field(entity: str, field: str) -> str:
    """A second editable field of the same record type (for the different-field case)."""
    for f in EDITABLE[entity]:
        if f != field:
            return f
    raise ValueError(f"{entity} has only one editable field; use --pair same or delete")


def build_delete(record: Dict[str, Any], entity: str, now_iso: str, device_id: str) -> Dict[str, Any]:
    """A delete (tombstone) based on the version the device pulled."""
    data = dict(record)
    data.update(deleted=True, updatedAt=now_iso, deviceId=device_id)
    return {
        "operationId": str(uuid.uuid4()),
        "entity": entity,
        "op": "delete",
        "recordId": record["id"],
        "baseVersion": record["version"],
        "changedFields": ["deleted"],
        "data": data,
    }


def count_outcomes(mode: str, clinic: List[Dict[str, Any]], phm: List[Dict[str, Any]],
                   phm_results: List[Dict[str, Any]], final: Dict[str, Dict[str, Any]]) -> Dict[str, int]:
    """Per record: did the clinic's edit and the PHM's edit survive in the active record?

    An edit that did not survive counts as `flagged` if the server raised a conflict for that
    record, otherwise as a `silent_overwrite`.
    """
    flagged_ids = {r["recordId"] for r in phm_results if r["status"] in ("conflictFlagged",)}
    conflict_ids = {r["recordId"] for r in phm_results if r["status"].startswith("conflict")}
    out = Counter()
    for c, p in zip(clinic, phm):
        rid = c["recordId"]
        rec = final.get(rid, {})
        cf = c["changedFields"][0]
        clinic_kept = rec.get(cf) == c["data"][cf] and not rec.get("deleted")
        if mode == "delete":
            phm_kept = bool(rec.get("deleted"))
        else:
            pf = p["changedFields"][0]
            phm_kept = rec.get(pf) == p["data"][pf]
        for kept in (clinic_kept, phm_kept):
            if kept:
                out["edits_kept"] += 1
            elif rid in flagged_ids:
                out["flagged_overwrites"] += 1
            else:
                out["silent_overwrites"] += 1
        out["conflicts_detected"] += rid in conflict_ids
    return {k: out.get(k, 0) for k in ("conflicts_detected", "edits_kept", "flagged_overwrites", "silent_overwrites")}


def run_pair(args, field: str) -> Dict[str, Any]:
    """Two-device E5 run (see the module docstring). Returns the CSV summary row."""
    clinic = Client(args.base_url, network_profile=args.network_profile, device_id=DEVICE_ID, strategy=args.strategy)
    phm = Client(args.base_url, network_profile=args.network_profile, device_id=PHM_DEVICE_ID, strategy=args.strategy)
    clinic.sign_in(SUPERVISOR_PHONE, device_id=DEVICE_ID)
    phm.sign_in(PHM_PHONE, device_id=PHM_DEVICE_ID)
    pulled, _ = phm.pull_all()  # the PHM's area, so she may push all of them
    targets = pick_records(pulled, args.entity, args.count, args.seed)

    rng = random.Random(args.seed)
    clinic_changes = [build_change(r, args.entity, field, rng, i + 1, utc_now_iso(), DEVICE_ID)
                      for i, r in enumerate(targets)]
    for chunk in batches(clinic_changes):
        clinic.push(DEVICE_ID, args.strategy, chunk)

    time.sleep(0.01)  # the PHM's edit is newer, as when she syncs after the clinic
    now = utc_now_iso()
    if args.pair == "delete":
        phm_changes = [build_delete(r, args.entity, now, PHM_DEVICE_ID) for r in targets]
    else:
        pf = field if args.pair == "same" else other_field(args.entity, field)
        phm_changes = [build_change(r, args.entity, pf, rng, 1000 + i, now, PHM_DEVICE_ID)
                       for i, r in enumerate(targets)]

    started = time.perf_counter()
    results: List[Dict[str, Any]] = []
    server_ms = 0
    for chunk in batches(phm_changes):
        results.extend(phm.push(PHM_DEVICE_ID, args.strategy, chunk)["results"])
        server_ms += phm.last_server_ms or 0
    elapsed_ms = round((time.perf_counter() - started) * 1000)

    final_changes, _ = phm.pull_all()
    final = {r["id"]: r for e, r in final_changes if e == args.entity}
    return {
        "run_id": args.run_id or f"E5-{args.count}-{args.strategy}-{args.pair}",
        "at": now,
        "strategy": args.strategy,
        "pair": args.pair,
        "entity": args.entity,
        "field": field,
        "edits": len(targets),
        "phm_push_ms": elapsed_ms,
        "server_ms": server_ms,
        **summarize(results),
        **count_outcomes(args.pair, clinic_changes, phm_changes, results, final),
    }


def write_csv(path: Optional[str], summary: Dict[str, Any]) -> None:
    """Appends one row; writes the header when the file is new."""
    if not path:
        return
    new_file = not os.path.exists(path)
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "a", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(summary))
        if new_file:
            writer.writeheader()
        writer.writerow(summary)


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--base-url", default="http://localhost:5000")
    parser.add_argument("--count", type=int, required=True, help="records to edit (E5: 10 / 50 / 100)")
    parser.add_argument("--strategy", choices=["S1", "S2", "S3"], required=True)
    parser.add_argument("--entity", choices=sorted(EDITABLE), default="growthMeasurement")
    parser.add_argument("--field", help="field to change (default: first editable field of the entity)")
    parser.add_argument("--seed", type=int, default=1, help="same seed = same records chosen")
    parser.add_argument("--network-profile", default="4G")
    parser.add_argument("--run-id", default=None, help="label stored in the CSV row")
    parser.add_argument("--csv", help="append the summary to this CSV file")
    parser.add_argument("--pair", choices=["diff", "same", "delete"],
                        help="E5 two-device mode: the script also plays the PHM (see the docstring)")
    args = parser.parse_args(argv)

    field = args.field or EDITABLE[args.entity][0]
    if field not in EDITABLE[args.entity]:
        parser.error(f"--field for {args.entity} must be one of {EDITABLE[args.entity]}")

    if args.pair:
        try:
            summary = run_pair(args, field)
        except (ApiError, ValueError) as err:
            print(f"Error: {err}", file=sys.stderr)
            return 1
        print(json.dumps(summary, indent=2))
        write_csv(args.csv, summary)
        return 0

    client = Client(args.base_url, network_profile=args.network_profile, device_id=DEVICE_ID, strategy=args.strategy)
    try:
        client.sign_in(SUPERVISOR_PHONE, device_id=DEVICE_ID)
        pulled, _ = client.pull_all()
        targets = pick_records(pulled, args.entity, args.count, args.seed)

        rng = random.Random(args.seed)
        now = utc_now_iso()
        changes = [build_change(r, args.entity, field, rng, i + 1, now) for i, r in enumerate(targets)]

        started = time.perf_counter()
        results: List[Dict[str, Any]] = []
        for chunk in batches(changes):
            results.extend(client.push(DEVICE_ID, args.strategy, chunk)["results"])
        elapsed_ms = round((time.perf_counter() - started) * 1000)
    except (ApiError, ValueError) as err:
        print(f"Error: {err}", file=sys.stderr)
        return 1

    summary = {
        "run_id": args.run_id or f"{args.strategy}-{args.entity}-{field}-{args.count}",
        "at": now,
        "strategy": args.strategy,
        "entity": args.entity,
        "field": field,
        "edited": len(changes),
        "push_ms": elapsed_ms,
        **summarize(results),
    }
    print(json.dumps(summary, indent=2))

    write_csv(args.csv, summary)
    return 0


if __name__ == "__main__":
    sys.exit(main())
