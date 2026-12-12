"""Local official-core traffic tests; no VPS/Cloudflare/TUN claims.

Input server.json/client.json must come from client-warp-regression.sh.
TLS terminates at Cloudflare in production; this local WS harness removes TLS.
"""
import copy
import http.server
import json
import pathlib
import socket
import struct
import subprocess
import sys
import threading
import time

core, output = sys.argv[1], pathlib.Path(sys.argv[2])
processes, resources = [], []


def port():
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def exact(sock, count):
    data = b""
    while len(data) < count:
        part = sock.recv(count - len(data))
        if not part:
            raise ConnectionError("unexpected EOF")
        data += part
    return data


def start(config, name, listen):
    path = output / f"{name}.json"
    path.write_text(json.dumps(config), encoding="utf-8")
    log = (output / f"{name}.log").open("w", encoding="utf-8")
    proc = subprocess.Popen([core, "run", "-c", str(path)], stdout=log, stderr=log)
    processes.append((proc, log))
    for _ in range(100):
        if proc.poll() is not None:
            raise RuntimeError(f"{name} exited; inspect {name}.log")
        try:
            with socket.create_connection(("127.0.0.1", listen), timeout=0.1):
                return proc
        except OSError:
            time.sleep(0.05)
    raise TimeoutError(name)


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body = b"IPv6" if ":" in self.client_address[0] else b"IPv4"
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


class IPv6Server(http.server.ThreadingHTTPServer):
    address_family = socket.AF_INET6


def dns_loop(sock):
    while True:
        try:
            data, source = sock.recvfrom(4096)
        except OSError:
            return
        end = 12
        while data[end]:
            end += data[end] + 1
        end += 1
        kind = struct.unpack("!H", data[end:end + 2])[0]
        address = socket.inet_pton(socket.AF_INET if kind == 1 else socket.AF_INET6,
                                  "127.0.0.1" if kind == 1 else "::1") if kind in (1, 28) else b""
        answer = b"\xc0\x0c" + struct.pack("!HHIH", kind, 1, 60, len(address)) + address if address else b""
        sock.sendto(data[:2] + struct.pack("!HHHHH", 0x8180, 1, bool(answer), 0, 0)
                    + data[12:end + 4] + answer, source)


def udp_loop(sock):
    while True:
        try:
            data, source = sock.recvfrom(2048)
            sock.sendto(data, source)
        except OSError:
            return


def udp_request(socks_port, echo_port):
    with socket.create_connection(("127.0.0.1", socks_port), timeout=2) as control:
        control.sendall(b"\x05\x01\x00")
        assert exact(control, 2) == b"\x05\x00"
        control.sendall(b"\x05\x03\x00\x01" + bytes(6))
        response = exact(control, 4)
        assert response[:2] == b"\x05\x00", response
        family = response[3]
        address = exact(control, 4 if family == 1 else 16)
        relay_port = struct.unpack("!H", exact(control, 2))[0]
        relay = socket.inet_ntop(socket.AF_INET if family == 1 else socket.AF_INET6, address)
        if relay == "0.0.0.0":
            relay = "127.0.0.1"
        with socket.socket(socket.AF_INET if family == 1 else socket.AF_INET6, socket.SOCK_DGRAM) as sock:
            sock.settimeout(1.2)
            payload = b"\x00\x00\x00\x01\x7f\x00\x00\x01" + struct.pack("!H", echo_port) + b"udp-ok"
            sock.sendto(payload, (relay, relay_port))
            return sock.recvfrom(2048)[0].endswith(b"udp-ok")


def request(socks_port, host, http_port):
    return subprocess.run(["curl", "-fsS", "--noproxy", "", "--max-time", "5",
                           "--socks5-hostname", f"127.0.0.1:{socks_port}",
                           f"http://{host}:{http_port}/"], capture_output=True, text=True)


try:
    http4 = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    http6 = IPv6Server(("::1", http4.server_port), Handler)
    for server in (http4, http6):
        resources.append(server)
        threading.Thread(target=server.serve_forever, daemon=True).start()
    dns = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    dns.bind(("127.0.0.1", 0))
    resources.append(dns)
    threading.Thread(target=dns_loop, args=(dns,), daemon=True).start()
    echo = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    echo.bind(("127.0.0.1", 0))
    resources.append(echo)
    threading.Thread(target=udp_loop, args=(echo,), daemon=True).start()
    local_dns = [{"type": "udp", "tag": "local", "server": "127.0.0.1", "server_port": dns.getsockname()[1]}]
    socks_hop, http_hop = port(), port()
    hop = {"dns": {"servers": local_dns}, "inbounds": [
        {"type": kind, "tag": kind, "listen": "127.0.0.1", "listen_port": listen,
         "users": [{"username": "user", "password": "pass"}]}
        for kind, listen in [("socks", socks_hop), ("http", http_hop)]],
        "outbounds": [{"type": "direct", "tag": "direct", "domain_resolver": "local"}],
        "route": {"final": "direct"}}
    start(hop, "hop", socks_hop)
    template = json.loads((output / "server.json").read_text(encoding="utf-8"))
    clients = [node for node in json.loads((output / "client.json").read_text(encoding="utf-8"))["outbounds"]
               if node["type"] in ("vless", "vmess", "trojan")]
    for family in (4, 6):
        server = copy.deepcopy(template)
        server["dns"]["servers"] = local_dns
        server["experimental"]["clash_api"]["external_controller"] = f"127.0.0.1:{port()}"
        for rule in server["route"]["rules"]:
            if "domain_suffix" in rule:
                rule["domain_suffix"] = ["egress.test"]
            if rule["action"] == "resolve":
                rule["strategy"] = f"ipv{family}_only"
        for outbound in server["outbounds"]:
            if outbound["type"] in ("http", "socks"):
                outbound.update(server="127.0.0.1", server_port=http_hop if outbound["type"] == "http" else socks_hop)
                if outbound["tag"] == "warp":
                    outbound.update(username="user", password="pass")
        for inbound in server["inbounds"]:
            inbound["listen_port"] = port()
        start(server, f"server-{family}", server["inbounds"][0]["listen_port"])
        for index, node in enumerate(clients):
            node = copy.deepcopy(node)
            node.update(server="127.0.0.1", server_port=server["inbounds"][index]["listen_port"])
            node.pop("tls", None)
            node.pop("network", None)  # Exercise the server UDP rejection independently of the client guard.
            listen = port()
            client = {"inbounds": [{"type": "socks", "listen": "127.0.0.1", "listen_port": listen}],
                      "outbounds": [node], "route": {"final": node["tag"]}}
            start(client, f"client-{family}-{index}", listen)
            result = request(listen, "egress.test", http4.server_port)
            assert result.returncode == 0 and result.stdout == f"IPv{family}", (family, node["type"], result)
            result = request(listen, "127.0.0.1", http4.server_port)
            assert result.returncode == 0 and result.stdout == "IPv4", (node["type"], result)
            try:
                udp_ok = udp_request(listen, echo.getsockname()[1])
            except (TimeoutError, ConnectionError, OSError):
                udp_ok = False
            assert udp_ok == (index != 0), ("HTTP UDP must fail; SOCKS/direct UDP must pass", index, udp_ok)
            # Wrong credentials must fail even when the WS transport itself is reachable.
            bad = copy.deepcopy(client)
            bad_port = port()
            bad["inbounds"][0]["listen_port"] = bad_port
            field = "password" if node["type"] == "trojan" else "uuid"
            bad["outbounds"][0][field] = "22222222-2222-4222-8222-222222222222"
            start(bad, f"wrong-auth-{family}-{index}", bad_port)
            assert request(bad_port, "127.0.0.1", http4.server_port).returncode != 0
            print(f"{node['type'].upper()}_WS_AUTH_TCP_UDP_WARP_IPV{family}_OK", flush=True)
    print("CLIENT_WARP_RUNTIME_OK", flush=True)
finally:
    for proc, log in reversed(processes):
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
        log.close()
    for item in resources:
        if isinstance(item, http.server.HTTPServer):
            item.shutdown()
            item.server_close()
        else:
            item.close()
