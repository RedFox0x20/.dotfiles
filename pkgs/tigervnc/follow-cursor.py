import json
import os
import socket

directory = os.path.join(
    os.environ["XDG_RUNTIME_DIR"],
    "hypr",
    os.environ["HYPRLAND_INSTANCE_SIGNATURE"],
)


def connect(name):
    connection = socket.socket(socket.AF_UNIX)
    connection.connect(os.path.join(directory, name))
    return connection


# Before asking for the current monitor, to not miss a change in between
events = connect(".socket2.sock").makefile(errors="replace")

with connect(".socket.sock") as request:
    request.sendall(b"j/monitors")
    for monitor in json.load(request.makefile()):
        if monitor["focused"]:
            print(monitor["name"], flush=True)

for line in events:
    event, _, data = line.rstrip("\n").partition(">>")
    if event == "focusedmon":  # data: monitor,workspace
        print(data.split(",")[0], flush=True)
