# Prints the name of the monitor that the cursor is on in Hyprland, now and each
# time it changes, for W0VNCSERVER_FOLLOW_COMMAND. Hyprland focuses the monitor
# under the cursor, and moves the cursor along when the focus goes to another
# monitor.
{ writers }:

writers.writePython3Bin "vnc-follow-cursor" { } (builtins.readFile ./follow-cursor.py)
