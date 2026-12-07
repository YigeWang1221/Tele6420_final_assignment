#!/usr/bin/env python3
"""Load generator that drives the Flask ASG to scale out.

    python3 scripts/load_test.py --url http://<alb-dns>/api/items --concurrency 200 --duration 600

Sends GET requests from N worker threads for a fixed duration and prints
throughput, error rate and latency every few seconds. Stop early with Ctrl+C.
Dependencies: Python 3.8+ and `requests` (pip install requests).

Tip: with the default alarms the ASG adds an instance after CPU > 8% for 2 minutes
(then one more every 2-minute cooldown) and removes one after CPU < 3% for 2 minutes,
so run for 10+ minutes
and keep watching (scripts/watch_scaling.sh) after it ends.
"""
from __future__ import annotations

import argparse
import statistics
import threading
import time
from collections import Counter

import requests


class Stats:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.latencies: list[float] = []
        self.codes: Counter = Counter()
        self.servers: Counter = Counter()

    def record(self, code: str, latency: float, server: str | None) -> None:
        with self.lock:
            self.codes[code] += 1
            self.latencies.append(latency)
            if server:
                self.servers[server] += 1

    def drain(self):
        with self.lock:
            snap = (self.latencies, self.codes, self.servers)
            self.latencies, self.codes, self.servers = [], Counter(), Counter()
            return snap


def worker(url: str, timeout: float, stop: threading.Event, stats: Stats) -> None:
    session = requests.Session()
    while not stop.is_set():
        start = time.perf_counter()
        try:
            resp = session.get(url, timeout=timeout)
            stats.record(str(resp.status_code), time.perf_counter() - start, resp.headers.get("X-Served-By"))
        except requests.RequestException as exc:
            stats.record(type(exc).__name__, time.perf_counter() - start, None)


def pct(values: list[float], p: float) -> float:
    if not values:
        return 0.0
    values = sorted(values)
    return values[min(len(values) - 1, int(len(values) * p))] * 1000


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--url", required=True, help="e.g. http://<alb-dns>/api/items")
    parser.add_argument("--concurrency", type=int, default=100, help="worker threads (default 100)")
    parser.add_argument("--duration", type=int, default=600, help="seconds to run (default 600)")
    parser.add_argument("--timeout", type=float, default=5.0, help="per-request timeout in seconds")
    parser.add_argument("--report-every", type=int, default=10, help="seconds between reports")
    args = parser.parse_args()

    stats, stop = Stats(), threading.Event()
    threads = [
        threading.Thread(target=worker, args=(args.url, args.timeout, stop, stats), daemon=True)
        for _ in range(args.concurrency)
    ]
    print(f"Load test: {args.url}  concurrency={args.concurrency}  duration={args.duration}s")
    for t in threads:
        t.start()

    began = time.time()
    totals: Counter = Counter()
    try:
        while time.time() - began < args.duration:
            time.sleep(args.report_every)
            latencies, codes, servers = stats.drain()
            totals.update(codes)
            n = sum(codes.values())
            ok = codes.get("200", 0)
            print(
                f"[{time.strftime('%H:%M:%S')}] t+{int(time.time() - began):>4}s "
                f"rps={n / args.report_every:7.1f} ok={ok} err={n - ok} "
                f"p50={pct(latencies, 0.50):6.0f}ms p95={pct(latencies, 0.95):6.0f}ms "
                f"mean={(statistics.mean(latencies) * 1000 if latencies else 0):6.0f}ms "
                f"instances={len(servers)}",
                flush=True,
            )
    except KeyboardInterrupt:
        print("\nStopping early...")
    finally:
        stop.set()
        for t in threads:
            t.join(timeout=args.timeout + 1)

    print("\nTotals by status:", dict(totals))


if __name__ == "__main__":
    main()
