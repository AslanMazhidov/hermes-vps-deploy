#!/usr/bin/env python3
"""Print Telegram chat_id/thread_id pairs from getUpdates without exposing the bot token."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
from urllib.parse import quote
from urllib.request import urlopen

TOKEN_KEY = "TELEGRAM_BOT_TOKEN"


def token_from_env_file(path: Path) -> str | None:
    if not path.exists():
        return None
    for raw in path.read_text(encoding="utf-8").splitlines():
        entry = raw.strip()
        if not entry or entry.startswith("#") or "=" not in entry:
            continue
        name, value = entry.split("=", 1)
        if name.strip() == TOKEN_KEY:
            return value.strip().strip('"').strip("'")
    return None


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--env", default="/home/hermes/.hermes/.env", help="Path to the Hermes .env")
    parser.add_argument("--limit", type=int, default=100, help="getUpdates limit")
    return parser.parse_args()


def main() -> int:
    args = parse_args()

    token = os.environ.get(TOKEN_KEY) or token_from_env_file(Path(args.env))
    if not token:
        raise SystemExit(f"{TOKEN_KEY} not found in environment or .env")

    endpoint = f"https://api.telegram.org/bot{quote(token)}/getUpdates?limit={args.limit}"
    payload = json.load(urlopen(endpoint, timeout=15))

    records: list[tuple[str, str, str, str, str]] = []
    for update in payload.get("result", []):
        message = update.get("message") or update.get("edited_message") or {}
        if not message:
            continue
        chat = message.get("chat") or {}
        title = chat.get("title") or chat.get("username") or chat.get("first_name") or ""
        text = str(message.get("text") or message.get("caption") or "").replace("\n", " ")[:100]
        records.append(
            (
                str(chat.get("id", "")),
                str(message.get("message_thread_id") or ""),
                str(title),
                text,
                str(update.get("update_id", "")),
            )
        )

    print("chat_id\tthread_id\tchat_title\tlast_text\tupdate_id")
    already: set[tuple[str, str, str]] = set()
    for record in records:
        marker = (record[0], record[1], record[3])
        if marker in already:
            continue
        already.add(marker)
        print("\t".join(record))

    if not records:
        print("No updates returned. Send 'ping' in each Telegram topic, then run again.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
