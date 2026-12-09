#!/usr/bin/env python3
"""
Lightweight Azure Log Analytics Data Collector API shipper for Ubuntu Linux.
Ships real auth/syslog entries and host performance metrics to Log Analytics
when Azure Monitor Linux Agent cannot attach due to Entra ID Managed Identity quota.
"""
import base64
import datetime
import hashlib
import hmac
import json
import os
import shutil
import socket
import urllib.request

WORKSPACE_ID = os.environ["AZ_LAW_WORKSPACE_ID"]
SHARED_KEY = os.environ["AZ_LAW_SHARED_KEY"]
HOSTNAME = socket.gethostname()


def build_signature(customer_id: str, shared_key: str, date_rfc1123: str, content_length: int, method: str, content_type: str, resource: str) -> str:
    x_headers = f"x-ms-date:{date_rfc1123}"
    string_to_hash = f"{method}\n{content_length}\n{content_type}\n{x_headers}\n{resource}"
    bytes_to_hash = string_to_hash.encode("utf-8")
    decoded_key = base64.b64decode(shared_key)
    encoded_hash = base64.b64encode(hmac.new(decoded_key, bytes_to_hash, hashlib.sha256).digest()).decode("utf-8")
    return f"SharedKey {customer_id}:{encoded_hash}"


def post_log(log_type: str, records: list[dict]) -> int:
    if not records:
        return 0
    body = json.dumps(records).encode("utf-8")
    method = "POST"
    content_type = "application/json"
    resource = "/api/logs"
    rfc1123date = datetime.datetime.now(datetime.timezone.utc).strftime("%a, %d %b %Y %H:%M:%S GMT")
    signature = build_signature(WORKSPACE_ID, SHARED_KEY, rfc1123date, len(body), method, content_type, resource)
    uri = f"https://{WORKSPACE_ID}.ods.opinsights.azure.com{resource}?api-version=2016-04-01"
    req = urllib.request.Request(
        uri,
        data=body,
        headers={
            "content-type": content_type,
            "Authorization": signature,
            "Log-Type": log_type,
            "x-ms-date": rfc1123date,
        },
        method=method,
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        return resp.status


def tail_lines(path: str, max_lines: int = 80) -> list[str]:
    if not os.path.exists(path):
        return []
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        lines = fh.readlines()
    return [line.strip() for line in lines[-max_lines:] if line.strip()]


def collect_perf() -> list[dict]:
    load1, load5, load15 = os.getloadavg()
    mem_total_kb = 0
    mem_avail_kb = 0
    with open("/proc/meminfo", "r", encoding="utf-8") as fh:
        for line in fh:
            if line.startswith("MemTotal:"):
                mem_total_kb = int(line.split()[1])
            elif line.startswith("MemAvailable:"):
                mem_avail_kb = int(line.split()[1])
    disk = shutil.disk_usage("/")
    return [{
        "Computer": HOSTNAME,
        "Load1m": round(load1, 2),
        "Load5m": round(load5, 2),
        "MemTotalMB": round(mem_total_kb / 1024, 1),
        "MemAvailableMB": round(mem_avail_kb / 1024, 1),
        "MemUsedPct": round(100.0 * (mem_total_kb - mem_avail_kb) / max(mem_total_kb, 1), 1),
        "DiskUsedPct": round(100.0 * disk.used / max(disk.total, 1), 1),
        "DiskFreeGB": round(disk.free / (1024 ** 3), 2),
    }]


def main() -> None:
    auth_records = [
        {"Computer": HOSTNAME, "SourceLog": "auth.log", "RawMessage": line}
        for line in tail_lines("/var/log/auth.log", 80)
    ]
    sys_records = [
        {"Computer": HOSTNAME, "SourceLog": "syslog", "RawMessage": line}
        for line in tail_lines("/var/log/syslog", 50)
    ]
    perf_records = collect_perf()
    s1 = post_log("AlgionsAuth", auth_records)
    s2 = post_log("AlgionsSyslog", sys_records)
    s3 = post_log("AlgionsPerf", perf_records)
    print(f"Shipped auth={len(auth_records)}({s1}), syslog={len(sys_records)}({s2}), perf={len(perf_records)}({s3})")


if __name__ == "__main__":
    main()
