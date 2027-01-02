# Patches

Three programs are changed from what nixpkgs ships:

| Program | Changed because | Applied in |
|---|---|---|
| [hyprlauncher](#hyprlauncher) | It has no settings for spacing, and lacks a home view, filters and a full app list | [pkgs/hyprlauncher/default.nix](../pkgs/hyprlauncher/default.nix) |
| [hyprtoolkit](#hyprtoolkit) | hyprlauncher draws its window with this library, which needed two fixes | The same file |
| [TigerVNC](#tigervnc) | Its Wayland server mishandles several monitors, and monitors that go away | [pkgs/tigervnc/default.nix](../pkgs/tigervnc/default.nix) |

The patches apply only where they are used. There is no overlay, so `pkgs.hyprlauncher`,
`pkgs.hyprtoolkit` and `pkgs.tigervnc` are still the originals. In a module, get the patched launcher
with `pkgs.callPackage ../../pkgs/hyprlauncher { }`, and the VNC server with
`pkgs.callPackage ../../pkgs/tigervnc { }`.

Patched programs are compiled on this computer, as the public binary cache only has the originals.

To use them outside this configuration, see [Using the patches in your own flake](using-patches.md).

## hyprlauncher

The patches apply in this order, and each builds on the ones before it.

### 1. [spacing.patch](../pkgs/hyprlauncher/spacing.patch)

Makes the rows and the search box taller, and adds space around and between them. Icons take up a
slightly smaller part of their row.

### 2. [home.patch](../pkgs/hyprlauncher/home.patch)

**Home view.** The launcher opens on two columns, *Recently used* and *Commonly used*, instead of one
list. They come from the launch history that hyprlauncher already keeps, and show as many rows as fit
in the window. Left and Right switch between the columns.

This needs `show_apps_on_open = 1`, which is set in
[modules/home/hyprlauncher.nix](../modules/home/hyprlauncher.nix), and apps as the default finder.

**Filters.** Each kind of app can be hidden or shown with a key or a click:

| Key | Kind | Recognised by |
|---|---|---|
| F2 | Apps | Everything else |
| F3 | Settings | The category `Settings` in the desktop entry |
| F4 | Games | The category `Game`, or a `steam://rungameid/` address in the command |

These are the keys with all patches applied. With `home.patch` alone they are F1 to F3, as
`all-apps.patch` takes F1.

Steam gives every shortcut the category `Game`, even for apps such as Godot Engine. For these the
launcher looks up the type in Steam's own cache (`appcache/appinfo`), and applications and tools count as
apps. Steam doesn't document that cache and has changed it before. If the launcher can't read it, a Steam
shortcut counts as a game.

Steam is not needed. The Games filter is only there if at least one app is a game, from Steam or not,
which is checked each time the launcher opens.

They apply to the home view and to searches for apps, and are all on again each time the launcher
opens. Other lists, such as the clipboard menu, don't have them.

**Smaller changes.** Apps without an icon keep the space for one, so that names line up. The launch
history has a lock, because two threads now use it at once.

### 3. [all-apps.patch](../pkgs/hyprlauncher/all-apps.patch)

Adds a list of every app by name, opened with F1 or the button to the left of the filters. It follows
the filters, and is not limited to 50 results as a search is. Pressing F1 during a search clears the
search and shows the list. Page Up and Page Down now move by a page, in every view.

### 4. [preview.patch](../pkgs/hyprlauncher/preview.patch)

Only in the `hyprlauncher-preview` package, **never in the launcher you use**. It draws the launcher to
a PNG without opening a window or connecting to the desktop, so that changes can be checked without
disturbing the session:

    scripts/preview.sh launcher.png launcher            # the home view
    scripts/preview.sh launcher.png launcher fire       # after typing "fire"
    scripts/preview.sh launcher.png launcher "" F1,Down # after pressing keys

It adds the options `--render`, `--query` and `--keys`, and draws with hyprtoolkit's embedded mode. It
refuses Return and Escape, which would start an app or close the launcher. The script gives it a copy
of your launch history.

## hyprtoolkit

Only the copy that hyprlauncher uses has these patches.

- **[textbox-padding.patch](../pkgs/hyprtoolkit/textbox-padding.patch)** adds space around the text in
  the search box, so that it lines up with the icons below.
- **[keys-without-text.patch](../pkgs/hyprtoolkit/keys-without-text.patch)** passes on keys that don't
  type anything, such as F1 to F12, Home and End. The original drops them, so the filter keys and F1
  would do nothing. The preview sends keys to the launcher directly, so it does not test this patch.

## TigerVNC

These patches are for `w0vncserver`, the server that shares the running Wayland session. They also
apply in this order.

### 1. [pointer-output.patch](../pkgs/tigervnc/pointer-output.patch)

The server shares one monitor, but does not tell Hyprland which one its pointer belongs to. Hyprland
then spreads the pointer over all monitors, and clicks land in the wrong place. This ties the pointer
to the shared monitor.

### 2. [changing-screens.patch](../pkgs/tigervnc/changing-screens.patch)

The original picks a monitor once, when it starts, and stops working for good if that monitor goes
away. That happens easily: a monitor that is switched off can look unplugged. With the patch, the
server:

- picks the monitor each time someone logs in, preferring the one in `W0VNCSERVER_OUTPUT`
- exits if the shared monitor goes away or the connection to Hyprland is lost, so that systemd starts
  it again. The viewer has to reconnect.
- runs commands at two points, given in environment variables:

| Variable | Runs | Used here to |
|---|---|---|
| `W0VNCSERVER_START_COMMAND` | After login, before picking a monitor | Turn on sleeping monitors, and make sure there is at least a virtual one |
| `W0VNCSERVER_STOP_COMMAND` | After the last viewer leaves | Lock the session |

The commands themselves, and the values of these variables, are in
[modules/home/vnc.nix](../modules/home/vnc.nix).

### 3. [follow-pointer.patch](../pkgs/tigervnc/follow-pointer.patch)

The original shares a single monitor, so the others can't be reached. With the patch, the server shows
the monitor that the cursor is on. It switches when:

- the viewer's pointer is pushed against an edge that has another monitor behind it. Parts of an edge
  without a monitor behind them do nothing, as at the computer itself.
- the cursor moves to another monitor in another way, such as with the real mouse or a keyboard
  shortcut. Wayland doesn't tell programs where the cursor is, so the command in
  `W0VNCSERVER_FOLLOW_COMMAND` has to print the monitor's name each time it changes. Here that is
  [follow-cursor.py](../pkgs/tigervnc/follow-cursor.py), which listens to Hyprland. The server
  waits until the viewer's pointer has been still for 0.2 seconds. Without this command,
  only the edges switch monitors, so [use the two together](using-patches.md#tigervnc).

The picture takes the size of the new monitor. A viewer that doesn't support this is disconnected.
The edges are only found if the monitors touch and their scales are whole numbers.

### 4. [lost-connection.patch](../pkgs/tigervnc/lost-connection.patch)

If a viewer loses its network, nothing tells the server, which could take hours to notice. Until then
the session could stay unlocked. This checks viewers that are silent for 15 seconds, and disconnects
those that don't answer for another 15, which then locks the session.

## Also in pkgs/

[qmk-udev-rules.nix](../pkgs/qmk-udev-rules.nix) is not a patch but a newer version of a nixpkgs
package. The version in 26.11 lets any program read every raw HID device, and so record key presses.
Delete it when the [fix](https://github.com/NixOS/nixpkgs/pull/607710) reaches 26.11, and use
`hardware.keyboard.qmk.enable` instead.

## Maintaining the patches

The patches are written for the versions that `flake.lock` pins: hyprlauncher 0.1.7, hyprtoolkit 0.6.0
and TigerVNC 1.16.2 as of December 2026. A newer version can move the code they change, and the build
then stops with an error such as `Hunk #1 FAILED`. `update` puts the old `flake.lock` back when that
happens, so the system keeps working.

To check that they still apply and compile:

    nix build --no-link ~/.dotfiles#hyprlauncher ~/.dotfiles#hyprlauncher-preview \
      ~/.dotfiles#tigervnc ~/.dotfiles#vnc-follow-cursor
    ~/.dotfiles/scripts/rebuild.sh build    # everything

`scripts/check.sh` does not build, so it does not notice a patch that fails.

To fix or change a patch, start from the original source with the earlier patches applied. For
`all-apps.patch`, for example:

    cd ~/.dotfiles
    cp -r --no-preserve=mode "$(nix build --no-link --print-out-paths --inputs-from . nixpkgs#hyprlauncher.src)" /tmp/hyprlauncher
    cd /tmp/hyprlauncher
    git init -q
    patch -p1 < ~/.dotfiles/pkgs/hyprlauncher/spacing.patch
    patch -p1 < ~/.dotfiles/pkgs/hyprlauncher/home.patch
    git add -A
    patch -p1 < ~/.dotfiles/pkgs/hyprlauncher/all-apps.patch

Edit the code, then save the output of `git diff` as the new patch. Keep the description at the top of
the file, and check that the later patches still apply. If upstream has made a patch unnecessary, delete
the file and its line in the list of patches.
