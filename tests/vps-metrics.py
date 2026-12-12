"""Read CPU/cgroup memory and process RSS for AGS services on a Linux VPS."""
import json
import pathlib
import subprocess
import sys
import time

units = ["nginx", "argo-singbox-core", "argo-singbox-tunnel"]
if subprocess.run(["systemctl", "is-active", "--quiet", "warp-svc"], check=False).returncode == 0:
    units.append("warp-svc")
seconds = int(sys.argv[1]) if len(sys.argv) > 1 else 30


def properties(unit):
    output = subprocess.check_output(["systemctl", "show", unit, "-p", "ControlGroup", "-p", "NRestarts"], text=True)
    return dict(line.split("=", 1) for line in output.splitlines() if "=" in line)


def cpu(group):
    try:
        return int(dict(line.split() for line in (group / "cpu.stat").read_text().splitlines())["usage_usec"])
    except FileNotFoundError:
        return 0


def rss(group):
    total = 0
    try:
        pids = set((group / "cgroup.procs").read_text().split())
    except FileNotFoundError:
        return 0
    for pid in pids:
        try:
            line = next(line for line in pathlib.Path(f"/proc/{pid}/status").read_text().splitlines() if line.startswith("VmRSS:"))
            total += int(line.split()[1]) * 1024
        except (FileNotFoundError, StopIteration, ProcessLookupError):
            pass
    return total


initial = {unit: properties(unit) for unit in units}
groups = {unit: pathlib.Path("/sys/fs/cgroup") / initial[unit]["ControlGroup"].lstrip("/") for unit in units}
assert all(initial[unit]["ControlGroup"].startswith("/") and initial[unit]["ControlGroup"] != "/" for unit in units)
before = {unit: cpu(group) for unit, group in groups.items()}
peaks = dict.fromkeys(units, 0)
start = time.monotonic()
while time.monotonic() - start < seconds:
    for unit, group in groups.items():
        peaks[unit] = max(peaks[unit], rss(group))
    time.sleep(1)
elapsed = time.monotonic() - start
result = {}
for unit, group in groups.items():
    result[unit] = {"cpu_percent_one_core": round((cpu(group) - before[unit]) / elapsed / 10000, 3),
                    "peak_rss_mib": round(peaks[unit] / 1048576, 2),
                    "restart_delta": int(properties(unit)["NRestarts"]) - int(initial[unit]["NRestarts"])}
print(json.dumps({"seconds": round(elapsed, 1), "services": result}, indent=2))
