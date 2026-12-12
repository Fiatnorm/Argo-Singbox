"""Fetch installed subscription endpoints over verified public HTTPS."""
import base64
import json
import pathlib
import shlex
import sys
import urllib.request

values = {}
for line in pathlib.Path(sys.argv[1]).read_text().splitlines():
    if "=" in line:
        key, value = line.split("=", 1)
        parsed = shlex.split(value)
        values[key] = parsed[0] if parsed else ""
base = f"https://{values['ARGO_DOMAIN']}/{values['UUID']}"


def fetch(path, agent="AGS-test"):
    with urllib.request.urlopen(urllib.request.Request(base + path, headers={"User-Agent": agent}), timeout=20) as response:
        body = response.read()
        assert response.status == 200
        return body, response.headers.get_content_type()


raw, _ = fetch("/raw")
assert len(raw.splitlines()) == 3
encoded, _ = fetch("/base64")
assert base64.b64decode(encoded) == raw
clash, _ = fetch("/clash")
fingerprint = values.get("CLIENT_FINGERPRINT", "chrome")
assert clash.count(f"client-fingerprint: {fingerprint}".encode()) == 3
client, mime = fetch("/sing-box")
config = json.loads(client)
assert mime == "text/plain" and config["inbounds"][0]["type"] == "tun" and config["ntp"]["enabled"]
assert all(node["tls"]["utls"]["fingerprint"] == fingerprint for node in config["outbounds"] if "tls" in node)
for language in ("zh", "en"):
    html, _ = fetch(f"/index.{language}.html")
    assert b"AGS" in html and b"<html" in html
for agent, expected in [("sing-box/1.14.4", client), ("mihomo/1.19", clash), ("v2rayN/7", encoded)]:
    actual, _ = fetch("/auto", agent)
    assert actual == expected, agent
print("PUBLIC_HTTPS_PANEL_RAW_BASE64_CLASH_SINGBOX_ADAPTIVE_OK")
