# .dotfiles

NixOS and home-manager configuration for my desktop: a [Hyprland](https://hypr.land) session on
an AMD and NVIDIA machine, used for games and development. It is one flake, so a single rebuild
updates the system and the home directory together.

It is written for one computer and one user, `red`. Take what is useful, but expect to change the
disks, monitors, network and keys before using it elsewhere.

## What is set up

### Desktop

| | |
|---|---|
| Window manager | Hyprland, started through UWSM and configured in Lua |
| Bar, control panel, power menu, screenshots | [Quickshell](https://quickshell.org), written for this setup |
| App launcher | hyprlauncher, patched with a home view, filters, a list of all apps (F1) and more spacing |
| Lock and idle | hyprlock and hypridle: locks after 10 minutes, then turns the screens off |
| Login | greetd with tuigreet |
| Notifications | mako |
| Clipboard history | cliphist, with a menu to pick from |
| Terminal, files, browser | kitty, Dolphin, Brave |
| Look | dark theme for GTK, Qt and KDE apps; Inter and JetBrains Mono |

- The bar shows workspaces, system usage, the date and time, drives, addresses, volume, the microphone and the tray.
  It also shows the SSH and VNC servers and the key agents, and can start and stop them.
  Move the pointer onto the services for that, or onto the processor's usage to see each core.
  The date and time open a calendar.
- Moving the pointer onto the Tailscale address lists the computers on that network, also those that are offline,
  with buttons to connect to the services that answer: SSH, RDP, VNC, shared folders and web pages.
  Tailscale and its exit node are set there too.
- Moving the pointer into the top right corner opens a control panel: WiFi, Bluetooth, Tailscale,
  sound, the brightness of each monitor, and free disk space.
- Screenshots are saved in `~/Pictures/Screenshots` and copied. Recordings are saved in
  `~/Videos/Recordings`, with the sound of the computer or the microphone if you choose so; the bar
  shows their length, and stops them with a click.
- Both can wait 3, 5 or 10 seconds: click the delay in the toolbar, or press D. A countdown
  shows on the screen and in the bar; click the one in the bar or press Print to cancel.
- The screen flashes where a screenshot was taken.
- Each monitor has its own workspaces 1 to 10.
- Other programs get quieter while somebody talks in Discord. Easy Effects does that, and has an equalizer.
  Most of its settings are saved in `hosts/nixos/easyeffects`, to commit;
  [one file is not](docs/flake.md#settings-of-easy-effects).
- Brave, Discord and Steam open at login, each in its own place.

### Games

- Steam, with GameMode turned on for every game without launch options
- HDR for games only, and fullscreen games sent straight to the screen for lower latency
- The open NVIDIA kernel modules and the latest kernel, with `ntsync` for Proton
- The graphics card always in maximum performance mode

### Development

- VS Code with rust-analyzer, direnv and Claude Code. Telemetry is off.
- Rust through rustup, which installs the stable toolchain by itself
- direnv with nix-direnv, so that each project brings its own tools
- git, and the GitHub CLI

### Keys

- [Key Manager](https://github.com/RedFox0x20/KeyManager) is the agent for both SSH and GPG.
  Unlocked keys are forgotten after 4 hours, and when the screen locks.
- On the desktop, Key Manager asks for the passwords of keys in its own window. Without a desktop, or
  if the window fails, they are asked for in the terminal. Another dialog appears only for what Key
  Manager cannot ask yet: unknown servers, passwords of servers, and keys that only GnuPG has.
- SSH keys, and the hosts that use them, are managed in Key Manager. It keeps the hosts in
  `~/.ssh/keymanager.conf`.
- GPG keys are managed in Key Manager, which also sets up git to sign commits with one. Until then,
  commits are not signed.
- Private keys are never in this repository or in the Nix store.

### Remote access

- SSH from the home network and Tailscale, with keys only. See [how to connect](#connect-from-another-device).
- VNC of the running desktop, from Tailscale only. It shows the monitor that the cursor is on; push the
  pointer against an edge to go to the next one. The session locks when the viewer disconnects.
- After a restart, the desktop starts by itself, locked, so that VNC works with nobody there.
- Tailscale, also as an exit node for other devices

### Security

- The firewall blocks incoming connections by default
- sudo-rs instead of sudo, for administrators only
- DNS is encrypted if the server supports it
- Boot options cannot be edited in the boot menu

## Key bindings

The rest are in [hypr/hyprland.lua](hypr/hyprland.lua).

| Keys | Action |
|---|---|
| Super+Q, Super+E, Super+R | Terminal, files, app launcher |
| Super+C, Super+F, Super+V | Close, fullscreen or float the window |
| Super+arrows | Move the focus |
| Super+drag | Move the window; with the right button, resize it |
| Super+1 to 0 | Go to a workspace of this monitor; with Shift, move the window there |
| Super+scroll | Go through the workspaces in use on this monitor |
| Super+S | Scratchpad; with Shift, move the window there |
| Super+Shift+V | Clipboard history |
| Print | Take a screenshot or record: an area, a window, or a desktop |
| Shift+Print | Screenshot of all desktops at once |
| Super+Shift+C | Pick a color from the screen and copy it |
| Super+L, Super+Escape | Lock, power menu |
| Super+B | Show or hide the bar |
| Super+M | Mute the microphone |
| Super+N | Dismiss notifications |

## Install

This needs a computer that already runs NixOS, with the account `red` and a password for it. The
repository has to be at `~/.dotfiles`, because the desktop is linked from there. The script never
partitions or formats disks.

    nix-shell -p git
    git clone https://github.com/RedFox0x20/.dotfiles.git ~/.dotfiles

Before the first login, create the one settings file of Easy Effects that git ignores, or other programs
don't get quieter during calls. [Its contents are here](docs/flake.md#settings-of-easy-effects). Then run:

    ~/.dotfiles/scripts/install.sh

It checks that the disks match the configuration, and offers to detect the hardware again if they
don't. After a reboot, sign in to Tailscale with the command that the script shows. To sign commits,
create or import a GPG key in Key Manager and choose it for git there.

For GitHub over SSH, create a key with a password, or import one, and add the host:

    keymanager ssh generate id_github --algorithm ed25519
    keymanager ssh config --file hosts add-host github.com \
      User=git IdentityFile='~/.ssh/id_github' IdentitiesOnly=yes --save

Then add the output of `keymanager ssh public id_github` to <https://github.com/settings/keys>.

### Connect from another device

- **SSH:** add the device's public key to `~/.ssh/authorized_keys` on this computer, or to
  [remote-access.nix](hosts/nixos/remote-access.nix) followed by `nr`. Then connect as `red`. If the home
  network doesn't use 192.168.1.0/24, or the network cards have other names, change them in that file.
- **VNC:** connect TigerVNC or RealVNC Viewer to port 5900 of the Tailscale address, and log in as `red`
  with the login password. The viewer shows a fingerprint the first time. Accept it only if it matches
  the one from `journalctl --user -u w0vncserver` on this computer. Let the viewer scale the picture, as
  its size changes with the monitor.

## Daily use

| Command | |
|---|---|
| `nr` | Apply changes to the system and home configuration |
| `nr build` | Only check that everything builds |
| `update` | Update everything, also Rust: build, show what changes, and ask before switching |
| `scripts/check.sh` | Check the configuration without building it |
| `scripts/rollback.sh` | Go back to the previous version |
| `scripts/clean.sh` | Delete old versions to free disk space |
| `scripts/preview.sh` | Draw part of the bar or the launcher to an image, without opening a window |
| `scripts/fix-home-conflicts.sh` | Repair a rebuild that failed because files in the home directory are in the way |
| `scripts/keyboard-check.sh` | Find out why a Keychron keyboard doesn't work over its cable |

These scripts explain themselves with `--help`. Nothing updates by itself; a notification appears when
the packages are more than two weeks old.

Changes in `hypr/` and `quickshell/` apply as soon as a file is saved, without a rebuild.

## Layout

| Path | Contents |
|---|---|
| [flake.nix](flake.nix) | Inputs, and the one system, `nixos` |
| [hosts/nixos/](hosts/nixos) | This computer: disks, graphics, keyboard, sound settings, security, remote access |
| [home/red/](home/red) | This user: programs, keys, apps that start at login |
| [modules/nixos/](modules/nixos) | System half of each program, to share between computers |
| [modules/home/](modules/home) | User half of each program |
| [hypr/](hypr), [quickshell/](quickshell) | Hyprland, and the bar with the power menu and screenshots |
| [pkgs/](pkgs) | Patches for hyprlauncher and TigerVNC, and rules for a Keychron keyboard |
| [scripts/](scripts) | The commands above, and helpers that the modules package |
| [examples/hyprlauncher/](examples/hyprlauncher) | A flake that uses the patched hyprlauncher outside this setup |
| [docs/](docs) | How the flake works, and what each patch does |

To add a program, create a file in `modules/home` or `modules/nixos`, and import it in
[home/red/default.nix](home/red/default.nix) or [hosts/nixos/default.nix](hosts/nixos/default.nix).
