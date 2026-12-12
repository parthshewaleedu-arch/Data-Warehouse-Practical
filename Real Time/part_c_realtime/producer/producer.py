#!/usr/bin/env python3
"""
Part C4: FreshCart Real-Time Event Producer
Reads FreshCart_Realtime_Events.csv using csv.DictReader, converts amount to float,
replaces event_time with the current UTC timestamp, publishes JSON events to Kafka
topic 'grocery-events' at 1 event/second, and loops back to the start of the CSV
if needed for continuous demonstration.
"""

import csv
import json
import os
import signal
import sys
import time
from datetime import datetime, timezone
from kafka import KafkaProducer


BOOTSTRAP_SERVERS = os.environ.get("KAFKA_BOOTSTRAP_SERVERS", "localhost:9092")
TOPIC = os.environ.get("KAFKA_TOPIC", "grocery-events")
CSV_PATH = os.environ.get(
    "REALTIME_CSV_PATH",
    os.path.abspath(
        os.path.join(os.path.dirname(__file__), "..", "..", "FreshCart_Realtime_Events.csv")
    ),
)
SLEEP_SECONDS = float(os.environ.get("PRODUCER_SLEEP_SECONDS", "1.0"))
MAX_EVENTS = int(os.environ.get("PRODUCER_MAX_EVENTS", "0"))  # 0 = loop infinitely

running = True


def handle_sigterm(_signum, _frame):
    global running
    running = False


signal.signal(signal.SIGINT, handle_sigterm)
signal.signal(signal.SIGTERM, handle_sigterm)


def main():
    producer = KafkaProducer(
        bootstrap_servers=BOOTSTRAP_SERVERS,
        value_serializer=lambda v: json.dumps(v).encode("utf-8"),
        acks="all",
    )
    print(f"[PRODUCER] Connected to Kafka at {BOOTSTRAP_SERVERS}, topic='{TOPIC}'")
    print(f"[PRODUCER] Replay source: {CSV_PATH}")

    sent_count = 0
    cycle = 0

    try:
        while running:
            cycle += 1
            with open(CSV_PATH, mode="r", encoding="utf-8", newline="") as f:
                reader = csv.DictReader(f)
                for row in reader:
                    if not running:
                        break

                    utc_now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S")
                    event = {
                        "city": row["city"].strip(),
                        "product_category": row["product_category"].strip(),
                        "amount": float(row["amount"]),
                        "event_time": utc_now,
                    }

                    producer.send(TOPIC, value=event)
                    producer.flush()
                    sent_count += 1
                    print(
                        f"[{sent_count}] (cycle {cycle}) Sent event: {json.dumps(event)}",
                        flush=True,
                    )

                    if MAX_EVENTS > 0 and sent_count >= MAX_EVENTS:
                        running_flag = False
                        return

                    time.sleep(SLEEP_SECONDS)
    finally:
        producer.flush()
        producer.close()
        print(f"[PRODUCER] Stopped cleanly after sending {sent_count} events.")


if __name__ == "__main__":
    main()
