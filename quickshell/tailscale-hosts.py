"""Print the computers on the Tailscale network, as two lines of JSON:

  {"state": "Running", "hosts": [{"name": "laptop", "address": "100.64.0.2", "system": "linux",
    "self": false, "online": true, "lastSeen": "2026-12-30T22:58:00Z", "services": null}]}

The state is that of Tailscale, or empty if its service is stopped. The services are null
in the first line, which comes at once. The second has those that answer, such as
{"id": "ssh", "label": "SSH", "target": "laptop"}, where the target is for the client.
Used by TailscaleHosts.qml.
"""

import glob
import json
import os
import re
import socket
import subprocess
from concurrent.futures import ThreadPoolExecutor

TIMEOUT = 1.5  # seconds; enough for a connection through a relay

# These never run any of the services
PHONES = {"iOS", "android", "tvOS"}


def output(*command):
    try:
        return subprocess.run(
            command, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=5
        ).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def ssh_aliases(path="~/.ssh/config", depth=0):
    """The names of the hosts in the SSH configuration, without patterns."""
    names = []
    try:
        with open(os.path.expanduser(path), encoding="utf-8", errors="replace") as file:
            lines = file.read().splitlines()
    except OSError:
        return names
    for line in lines:
        match = re.match(r"\s*(host|include)(?:\s*=\s*|\s+)(.+)", line, re.IGNORECASE)
        if not match:
            continue
        words = [word.strip('"') for word in match[2].split()]
        if match[1].lower() == "host":
            names += [word for word in words if not re.search(r"[*?!]", word) and word[0] != "-"]
        elif depth < 5:
            for word in words:
                # Relative paths start in ~/.ssh
                pattern = os.path.join(os.path.expanduser("~/.ssh"), os.path.expanduser(word))
                for included in sorted(glob.glob(pattern)):
                    names += ssh_aliases(included, depth + 1)
    return list(dict.fromkeys(names))


def ssh_settings(name):
    """The address and port that ssh would use for a name."""
    settings = dict(line.split(" ", 1) for line in output("ssh", "-G", "--", name).splitlines() if " " in line)
    port = settings.get("port", "")
    return settings.get("hostname", name).lower().rstrip("."), int(port) if port.isdigit() else 22


def answers(address, port):
    try:
        with socket.create_connection((address, port), TIMEOUT):
            return True
    except OSError:
        return False


def find_services(host, domain, aliases, pool):
    """The services that answer on a host. Connects by name, for the keys and certificates."""
    address = host["address"]
    names = {domain.lower(), host["name"].lower(), address}
    # A host that is set up for SSH can have another user, key or port
    ssh, ssh_port = next(
        ((alias, port) for alias, (target, port) in aliases.items() if target in names),
        (domain, None),
    )
    if ssh_port is None:
        ssh_port = ssh_settings(domain)[1]

    ports = {"ssh": ssh_port, "rdp": 3389, "vnc": 5900, "files": 445, "http": 80, "https": 443}
    checks = {name: pool.submit(answers, address, port) for name, port in ports.items()}
    found = {name for name, check in checks.items() if check.result()}
    # Without encryption if there is a choice, as few hosts have a certificate that the
    # browser accepts. Those that do send it on to the encrypted page.
    web = "http" if "http" in found else "https"
    services = [
        ("ssh", "SSH", ssh),
        ("rdp", "RDP", domain),
        ("vnc", "VNC", domain),
        ("files", "Files", f"smb://{domain}/"),
        (web, "Web", f"{web}://{domain}/"),
    ]
    return [
        {"id": "web" if name == web else name, "label": label, "target": target}
        for name, label, target in services
        if name in found
    ]


def read_host(node, is_self):
    domain = node.get("DNSName", "").rstrip(".")
    address = (node.get("TailscaleIPs") or [""])[0]
    return domain or address, {
        # The host name of phones is often "localhost", so use the name on the network
        "name": domain.split(".")[0] or node.get("HostName", ""),
        "address": address,
        "system": node.get("OS", ""),
        "self": is_self,
        "online": node.get("Online") is True,
        # Tailscale gives the year 1 when it doesn't know
        "lastSeen": "" if node.get("LastSeen", "").startswith("0001") else node.get("LastSeen", ""),
        "services": None,
    }


def main():
    try:
        status = json.loads(output("tailscale", "status", "--json"))
    except ValueError:
        status = {}
    state = status.get("BackendState", "")
    nodes = []
    if state == "Running":
        nodes = [read_host(status["Self"], True)]
        nodes += [read_host(node, False) for node in (status.get("Peer") or {}).values()]
    nodes.sort(key=lambda node: (not node[1]["self"], not node[1]["online"], node[1]["name"].lower()))
    hosts = [host for _, host in nodes]
    print(json.dumps({"state": state, "hosts": hosts}), flush=True)

    # Separate pools, as the hosts wait for the checks of their ports
    with ThreadPoolExecutor(16) as host_pool, ThreadPoolExecutor(64) as port_pool:
        names = ssh_aliases()
        aliases = dict(zip(names, host_pool.map(ssh_settings, names)))
        checks = [
            (host, host_pool.submit(find_services, host, domain, aliases, port_pool))
            for domain, host in nodes
            if host["online"] and not host["self"] and host["address"] and host["system"] not in PHONES
        ]
        for host in hosts:
            host["services"] = []
        for host, check in checks:
            host["services"] = check.result()
    print(json.dumps({"state": state, "hosts": hosts}), flush=True)


if __name__ == "__main__":
    main()
