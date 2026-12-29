"""Print which applications answer on the SSH and GPG agent sockets, as JSON:

  {"ssh-agent": "OpenSSH", "gpg-agent": "GnuPG (when needed)"}

This looks at the sockets that programs really use, not at the services, so it also
notices when another application has taken over. Empty when nothing answers.
Used by SystemStatus.qml.
"""

import json
import os
import re
import socket
import struct
import subprocess

# Programs that are better known by another name
APPLICATIONS = {
    "ssh-agent": "OpenSSH",
    "gpg-agent": "GnuPG",
    "gnome-keyring-daemon": "GNOME Keyring",
    "gcr-ssh-agent": "GNOME (gcr)",
    "keymanager": "Key Manager",
}


def output(*command):
    try:
        return subprocess.run(command, capture_output=True, text=True, timeout=3).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return ""


def application(program):
    # Nix renames wrapped programs to .name-wrapped
    name = re.sub(r"^\.(.+)-wrapped$", r"\1", os.path.basename(program))
    return APPLICATIONS.get(name, name)


def process_application(pid):
    try:
        with open(f"/proc/{pid}/cmdline") as file:
            return application(file.read().split("\0")[0])
    except OSError:
        return ""


def listening_inodes(path):
    with open("/proc/net/unix") as file:
        lines = [line.split(maxsplit=7) for line in file]
    # Flag 0x10000 means listening
    return {
        f"socket:[{line[6]}]"
        for line in lines[1:]
        if len(line) == 8 and int(line[3], 16) & 0x10000 and line[7].strip() == path
    }


def holders(inodes):
    """The applications that have the socket open, except systemd, which only waits
    for the first connection. Leaves out processes that hide their open files."""
    found = set()
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            files = [os.readlink(entry) for entry in os.scandir(f"/proc/{pid}/fd")]
        except OSError:
            continue
        if not inodes.isdisjoint(files):
            found.add(process_application(pid))
    return found - {"", "systemd"}


def activated(path):
    """The application that systemd starts for the socket, or None if it isn't
    systemd's. Connecting to such a socket would start it."""
    try:
        sockets = json.loads(output("systemctl", "--user", "list-sockets", "--output=json"))
    except ValueError:
        return None
    unit = next((s.get("activates") for s in sockets if s.get("listen") == path), None)
    if not unit:
        return None
    show = output("systemctl", "--user", "show", "--property=MainPID,ExecStart", unit)
    pid = re.search(r"^MainPID=(\d+)$", show, re.M)
    if pid and pid[1] != "0":
        return process_application(pid[1])
    program = re.search(r"path=(\S+)", show)
    return f"{application(program[1]) if program else unit} (when needed)"


def peer(path):
    """The application that listens, according to the kernel. Works for ssh-agent,
    which hides its open files."""
    try:
        with socket.socket(socket.AF_UNIX) as connection:
            connection.settimeout(1)
            connection.connect(path)
            credentials = connection.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12)
    except OSError:
        return ""
    return process_application(struct.unpack("3i", credentials)[0])


def provider(path):
    path = os.path.realpath(path) if path else ""
    inodes = listening_inodes(path) if path else set()
    if not inodes:
        return ""
    found = holders(inodes)
    if found:
        return ", ".join(sorted(found))
    from_systemd = activated(path)
    return peer(path) if from_systemd is None else from_systemd


print(
    json.dumps(
        {
            "ssh-agent": provider(os.environ.get("SSH_AUTH_SOCK")),
            "gpg-agent": provider(output("gpgconf", "--list-dirs", "agent-socket")),
        }
    )
)
