"""Exercise an installed AGS subscription through real TLS/Cloudflare WS.

Usage: python3 live-vps-runtime.py CORE CLIENT_JSON EXPECTED_IP_FAMILY [SECONDS] [KEEPALIVE_SECONDS]
To verify WARP address-family selection, include get.geojs.io in the WARP rules.
Does not print node credentials.
"""
import concurrent.futures
import copy
import http.server
import http.client
import ipaddress
import json
import pathlib
import socket
import statistics
import struct
import subprocess
import sys
import tempfile
import threading
import time

core, subscription, family = sys.argv[1:4]
duration = int(sys.argv[4]) if len(sys.argv) > 4 else 30
keepalive_duration = int(sys.argv[5]) if len(sys.argv) > 5 else duration
assert family in ("4", "6") and duration > 0 and keepalive_duration > 0
nodes = [x for x in json.loads(pathlib.Path(subscription).read_text())["outbounds"]
         if x["type"] in ("vless", "vmess", "trojan")]
assert sorted(x["type"] for x in nodes) == ["trojan", "vless", "vmess"]
PAYLOAD = b"AGS-test-" * 8192


def free_port():
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def exact(sock, size):
    result = b""
    while len(result) < size:
        chunk = sock.recv(size - len(result))
        if not chunk:
            raise ConnectionError("unexpected EOF")
        result += chunk
    return result


def udp_request(port, destination):
    with socket.create_connection(("127.0.0.1", port), timeout=5) as control:
        control.sendall(b"\x05\x01\x00")
        assert exact(control, 2) == b"\x05\x00"
        control.sendall(b"\x05\x03\x00\x01" + bytes(6))
        response = exact(control, 4)
        assert response[:2] == b"\x05\x00"
        address = socket.inet_ntop(socket.AF_INET if response[3] == 1 else socket.AF_INET6,
                                  exact(control, 4 if response[3] == 1 else 16))
        relay = struct.unpack("!H", exact(control, 2))[0]
        if address == "0.0.0.0":
            address = "127.0.0.1"
        with socket.socket(socket.AF_INET if response[3] == 1 else socket.AF_INET6, socket.SOCK_DGRAM) as sock:
            sock.settimeout(5)
            sock.sendto(b"\0\0\0\1\x7f\0\0\1" + struct.pack("!H", destination) + b"AGS-UDP",
                        (address, relay))
            assert sock.recvfrom(2048)[0].endswith(b"AGS-UDP")


def request(port, url, timeout=15):
    return subprocess.run(["curl", "-fsS", "--noproxy", "", "--max-time", str(timeout),
                           "--socks5-hostname", f"127.0.0.1:{port}", url],
                          capture_output=True, timeout=timeout + 2)


class Payload(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        self.send_response(200)
        self.send_header("Content-Length", str(len(PAYLOAD)))
        self.end_headers()
        self.wfile.write(PAYLOAD)

    def log_message(self, *_):
        pass


def persistent_http(port, destination, seconds):
    """Send verified payloads over one SOCKS CONNECT socket; never reconnect."""
    with socket.create_connection(("127.0.0.1", port), timeout=15) as conn:
        conn.sendall(b"\x05\x01\x00")
        assert exact(conn, 2) == b"\x05\x00"
        conn.sendall(b"\x05\x01\x00\x01\x7f\x00\x00\x01" + struct.pack("!H", destination))
        reply = exact(conn, 4)
        assert reply[:3] == b"\x05\x00\x00"
        sizes = {1: 4, 4: 16}
        size = exact(conn, 1)[0] if reply[3] == 3 else sizes[reply[3]]
        exact(conn, size + 2)
        started = time.monotonic()
        count = 0
        while True:
            conn.sendall(b"GET / HTTP/1.1\r\nHost: localhost\r\nConnection: keep-alive\r\n\r\n")
            response = http.client.HTTPResponse(conn)
            try:
                response.begin()
                assert response.status == 200 and not response.will_close
                assert response.read() == PAYLOAD
            finally:
                response.close()
            count += 1
            remaining = seconds - (time.monotonic() - started)
            if remaining <= 0:
                return {"requests": count, "seconds": round(time.monotonic() - started, 2)}
            # Deliberate idle gaps exercise connection persistence as well as transfer.
            time.sleep(min(30, remaining))


def echo_loop(sock):
    while True:
        try:
            data, peer = sock.recvfrom(4096)
            sock.sendto(data, peer)
        except OSError:
            return


processes = []
payload_server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Payload)
threading.Thread(target=payload_server.serve_forever, daemon=True).start()
echo = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
echo.bind(("127.0.0.1", 0))
threading.Thread(target=echo_loop, args=(echo,), daemon=True).start()
try:
    with tempfile.TemporaryDirectory(prefix="ags-live-") as directory:
        root = pathlib.Path(directory)

        def launch(fingerprint, wrong_auth=False):
            outbounds = copy.deepcopy(nodes)
            ports = [free_port() for _ in outbounds]
            for node in outbounds:
                node["tls"]["utls"]["fingerprint"] = fingerprint
                if wrong_auth:
                    node["password" if node["type"] == "trojan" else "uuid"] = "22222222-2222-4222-8222-222222222222"
            config = {"log": {"level": "warn"},
                      "dns": {"servers": [{"type": "local", "tag": "local"}]},
                      "inbounds": [{"type": "socks", "tag": f"s{i}", "listen": "127.0.0.1", "listen_port": p}
                                   for i, p in enumerate(ports)],
                      "outbounds": outbounds,
                      "route": {"default_domain_resolver": "local", "rules": [
                          {"inbound": [f"s{i}"], "action": "route", "outbound": node["tag"]}
                          for i, node in enumerate(outbounds)]}}
            path = root / f"{fingerprint}-{wrong_auth}.json"
            path.write_text(json.dumps(config))
            log = (root / f"{fingerprint}-{wrong_auth}.log").open("w")
            proc = subprocess.Popen([core, "run", "-c", str(path)], stdout=log, stderr=log)
            processes.append((proc, log))
            for _ in range(100):
                assert proc.poll() is None, "test client exited"
                try:
                    with socket.create_connection(("127.0.0.1", ports[0]), timeout=.1):
                        return ports
                except OSError:
                    time.sleep(.05)
            raise TimeoutError("client startup")

        stable_ports = None
        for fingerprint in ("chrome", "firefox"):
            ports = launch(fingerprint)
            for node, port in zip(nodes, ports):
                result = request(port, "https://get.geojs.io/v1/ip/geo.json")
                assert result.returncode == 0, (node["type"], fingerprint, "public HTTPS failed", result.stderr.decode())
                address = json.loads(result.stdout)["ip"]
                assert ipaddress.ip_address(address).version == int(family), ("egress address family", family)
                udp_request(port, echo.getsockname()[1])
                print(json.dumps({"protocol": node["type"], "fingerprint": fingerprint,
                                  "tls_auth_tcp_udp": "PASS", "egress_family": family}), flush=True)
            if fingerprint == "firefox":
                stable_ports = ports
        bad_ports = launch("chrome", True)
        for node, port in zip(nodes, bad_ports):
            assert request(port, f"http://127.0.0.1:{payload_server.server_port}/", 4).returncode != 0
            print(f"{node['type'].upper()}_WRONG_AUTH_REJECTED", flush=True)
        deadline = time.monotonic() + duration
        timings, failures, transferred = [], 0, 0

        def load(port):
            start = time.monotonic()
            result = request(port, f"http://127.0.0.1:{payload_server.server_port}/", 10)
            return time.monotonic() - start, result

        with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
            while time.monotonic() < deadline:
                for elapsed, result in pool.map(load, stable_ports * 2):
                    timings.append(elapsed)
                    success = result.returncode == 0 and result.stdout == PAYLOAD
                    failures += not success
                    if success:
                        transferred += len(result.stdout)
                time.sleep(.5)
        timings.sort()
        print(json.dumps({"stability_seconds": duration, "requests": len(timings), "failures": failures,
                          "payload_bytes": transferred, "latency_p50_ms": round(statistics.median(timings) * 1000, 1),
                          "latency_p95_ms": round(timings[int(len(timings) * .95)] * 1000, 1)}), flush=True)
        assert failures == 0
        with concurrent.futures.ThreadPoolExecutor(max_workers=len(stable_ports)) as pool:
            results = pool.map(lambda port: persistent_http(port, payload_server.server_port, keepalive_duration), stable_ports)
            for node, result in zip(nodes, results):
                print(json.dumps({"protocol": node["type"], "single_socket_keepalive": "PASS", **result}), flush=True)
finally:
    for proc, log in reversed(processes):
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
        log.close()
    payload_server.shutdown()
    payload_server.server_close()
    echo.close()
