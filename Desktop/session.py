from datetime import datetime, timedelta


def deadline(now, hour, minute):
    target = now.replace(hour=hour, minute=minute, second=0, microsecond=0)
    if target <= now:
        target += timedelta(days=1)
    # Normalize nonexistent local times on daylight-saving transitions.
    return datetime.fromtimestamp(target.timestamp())


def battery_blocks(limit, battery):
    if not limit or battery is None or battery.power_plugged is not False:
        return False
    return limit == 1 or battery.percent <= limit
