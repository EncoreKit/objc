"""Reads a GitHub check-runs response on stdin and exits non-zero unless every
required check's latest run passed and no other check failed.

Usage: gh api repos/OWNER/REPO/commits/SHA/check-runs | python3 -I check-ci-green.py "name1,name2"
"""
import json
import sys

OK = ("success", "neutral", "skipped")


def main() -> int:
    required = [n for n in sys.argv[1].split(",") if n]
    runs = json.load(sys.stdin)["check_runs"]
    latest = {}
    for run in runs:  # a re-run job leaves several runs under one name; the newest counts
        if run["name"] not in latest or run["id"] > latest[run["name"]]["id"]:
            latest[run["name"]] = run
    problems = []
    for name in required:
        run = latest.get(name)
        if run is None:
            problems.append(name + ": no run")
        elif run["status"] != "completed" or run["conclusion"] != "success":
            problems.append("%s: %s/%s" % (name, run["status"], run["conclusion"]))
    for name, run in latest.items():
        if name in required:
            continue
        if run["status"] != "completed":
            problems.append("%s: %s" % (name, run["status"]))
        elif run["conclusion"] not in OK:
            problems.append("%s: %s" % (name, run["conclusion"]))
    for p in problems:
        print("  " + p)
    if not problems:
        print("  CI green: " + ", ".join(required))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
