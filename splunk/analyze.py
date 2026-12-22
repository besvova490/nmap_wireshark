#!/usr/bin/env python3
"""Count the events for the 14 Splunk quiz use cases without Splunk.

Usage: python3 splunk/analyze.py [log_dir]
Prints a summary and writes every matching event as file:line: text
to splunk/matches/ucNN.txt.
"""
import re
import sys
from datetime import datetime
from pathlib import Path

HERE = Path(__file__).resolve().parent
LOGS = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "splunk_data"
OUT = HERE / "matches"
START, END = datetime(2023, 3, 1, 12), datetime(2023, 3, 2, 12)

SECURE_TS = re.compile(r"^\w{3} (\w{3} \d\d \d{4} \d\d:\d\d:\d\d)")
ACCESS_TS = re.compile(r"\[(\d\d/\w{3}/\d{4}:\d\d:\d\d:\d\d)\]")
STATUS = re.compile(r'HTTP[ /][\d.]+" (\d{3}) ')


def word(pattern):
    """Case-insensitive match at the start of a word, like a Splunk keyword."""
    return re.compile(r"(?<![A-Za-z0-9])" + pattern, re.IGNORECASE)


FAIL, ACCEPT, ROOT = word("fail"), word("accept"), word(r"root(?![A-Za-z0-9])")


def failed_root(line):
    return bool(FAIL.search(line) and ROOT.search(line))


def status(prefix):
    def match(line):
        found = STATUS.search(line)
        return bool(found and found[1].startswith(prefix))
    return match


# number, title, log file name, host (None = all hosts), predicate
USE_CASES = [
    (1, "failed root login, mailsv", "secure.log", "mailsv", failed_root),
    (2, "failed root login, www1", "secure.log", "www1", failed_root),
    (3, "failed root login, www2", "secure.log", "www2", failed_root),
    (4, "HTTP 40x, all web hosts", "access.log", None, status("40")),
    (5, "HTTP 40x, www1", "access.log", "www1", status("40")),
    (6, "HTTP 40x, www3", "access.log", "www3", status("40")),
    (7, "HTTP 50x, all web hosts", "access.log", None, status("50")),
    (8, "HTTP 50x, www2", "access.log", "www2", status("50")),
    (9, "HTTP 50x, www3", "access.log", "www3", status("50")),
    (10, "SSH accepted, all hosts", "secure.log", None, ACCEPT.search),
    (11, "SSH failed, all hosts", "secure.log", None, FAIL.search),
    (12, "SSH failed, www2", "secure.log", "www2", FAIL.search),
    (13, "SSH accepted, www3", "secure.log", "www3", ACCEPT.search),
    (14, "SSH accepted, mailsv", "secure.log", "mailsv", ACCEPT.search),
]


def events_in_window(path):
    """Yield (line number, text) for events inside the quiz time range."""
    if path.name == "access.log":
        pattern, fmt = ACCESS_TS, "%d/%b/%Y:%H:%M:%S"
    else:
        pattern, fmt = SECURE_TS, "%b %d %Y %H:%M:%S"
    with path.open(encoding="utf-8", errors="replace") as log:
        for number, line in enumerate(log, 1):
            found = pattern.search(line)
            if found and START <= datetime.strptime(found[1], fmt) < END:
                yield number, line.rstrip()


def main():
    paths = sorted(LOGS.glob("*/secure.log")) + sorted(LOGS.glob("*/access.log"))
    if not paths:
        sys.exit(f"No logs found in {LOGS}")
    events = {path: list(events_in_window(path)) for path in paths}
    OUT.mkdir(exist_ok=True)

    for uc, title, name, host, matches in USE_CASES:
        rows, per_file = [], []
        for path, lines in events.items():
            if path.name != name or (host and path.parent.name != host):
                continue
            source = f"{path.parent.name}/{path.name}"
            hits = [(n, text) for n, text in lines if matches(text)]
            if hits:
                rows += [f"{source}:{n}: {text}" for n, text in hits]
                per_file.append(f"    {source}: {len(hits)} events, "
                                f"lines {hits[0][0]}..{hits[-1][0]}")
        (OUT / f"uc{uc:02}.txt").write_text("\n".join(rows) + "\n", encoding="utf-8")
        print(f"UC{uc:<3}{title:<28}{len(rows):>6}")
        print("\n".join(per_file))


if __name__ == "__main__":
    main()
