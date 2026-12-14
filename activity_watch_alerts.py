#!/usr/bin/env -S uv run --script

# /// script
# requires-python = ">=3.9"
# dependencies = [
#     "aw-client",
# ]
# ///

import random
import subprocess
from datetime import datetime, timezone

from aw_client import ActivityWatchClient

LOGO = "/Applications/ActivityWatch.app/Contents/Resources/aw_qt/media/logo/logo.png"
QUOTES = [
    "Time is what we use worst.",
    "Lost time is never found again.",
    "Time will not delay.",
    "Schedule your priorities.",
    "Time is the most valuable thing to spend.",
    "We waste much of our time.",
    "Your time is limited.",
    "Make the days count.",
    "Be mindful of time.",
]


def get_nonafk_events(client, timeperiods):
    query = """afk_events = query_bucket(find_bucket("aw-watcher-afk_"));
window_events = query_bucket(find_bucket("aw-watcher-window_"));
window_events = filter_period_intersect(window_events, filter_keyvals(afk_events, "status", ["not-afk"]));
RETURN = merge_events_by_keys(window_events, ["app", "title"]);"""
    return client.query(query, timeperiods)[0]


def main():
    client = ActivityWatchClient("alerts-script")
    now = datetime.now(timezone.utc).astimezone()
    timeperiods = [(now.replace(hour=0, minute=0, second=0), now)]
    events = get_nonafk_events(client, timeperiods)

    total_time_secs = sum(event["duration"] for event in events)
    hours = total_time_secs / 3600
    title = f"Screen Time: {hours:.1f} hours"
    print(title)

    # show mac notification
    subprocess.run(
        [
            "terminal-notifier",
            "-title", title,
            "-message", random.choice(QUOTES),
            "-contentImage", LOGO,
        ]
    )


if __name__ == "__main__":
    main()
