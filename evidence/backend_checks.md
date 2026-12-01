# Backend evidence: sendDailyReminders (Functions emulator), 2026-11-30 19:04 EST

## 8 PM New York time (inside reminder window)
{
    "checked": 1,
    "results": [
        {
            "uid": "YZCz6DAh3oQGlEET9GgqZqaI1uKR",
            "deliver": false,
            "reason": "already_checked_in",
            "delivery": null
        }
    ]
}

## 11 PM New York time (quiet hours)
{
    "checked": 1,
    "results": [
        {
            "uid": "YZCz6DAh3oQGlEET9GgqZqaI1uKR",
            "deliver": false,
            "reason": "quiet_hours",
            "delivery": null
        }
    ]
}

## invalid input
{"error":"invalid now"}
