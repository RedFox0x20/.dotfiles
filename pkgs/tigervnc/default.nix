# TigerVNC with a Wayland server (w0vncserver) that handles several monitors, and
# monitors that go away. Its settings are environment variables (docs/patches.md).
{ tigervnc }:

tigervnc.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [
    ./pointer-output.patch
    ./changing-screens.patch
    ./follow-pointer.patch
    ./lost-connection.patch
  ];
})
