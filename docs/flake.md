# How the flake works

[flake.nix](../flake.nix) describes one computer, `nixos`, with one user, `red`. home-manager is part
of the system configuration, so one rebuild updates the system and the home directory together, and one
rollback reverts both.

```
flake.nix
└── nixosConfigurations.nixos
    └── hosts/nixos/                this computer
        ├── modules/nixos/*.nix     system half of each program
        └── home-manager
            └── home/red/           this user
                └── modules/home/*.nix    user half of each program
```

## Inputs

| Input | Used for |
|---|---|
| `nixpkgs` | All packages and NixOS itself, from the 26.11 release |
| `home-manager` | The home directory, from the matching release |
| `keymanager` | [Key Manager](https://github.com/RedFox0x20/KeyManager), the SSH and GPG agent. Its home-manager module is imported in [home/red/keys.nix](../home/red/keys.nix). |

The last two use `inputs.nixpkgs.follows = "nixpkgs"`, so they share this flake's nixpkgs instead of
bringing their own copy. [flake.lock](../flake.lock) pins the exact commit of every input, and only
changes when you update.

When moving to a new NixOS release, change the `nixpkgs` and `home-manager` branches together. Leave
both `stateVersion` settings alone: they record the first installed version, not the current one.

## Outputs

| Output | What it is |
|---|---|
| `nixosConfigurations.nixos` | The whole system. `nr` builds this one. |
| `packages.x86_64-linux.hyprlauncher` | The patched launcher, for use in other flakes. See the [example](../examples/hyprlauncher/flake.nix). |
| `packages.x86_64-linux.tigervnc` | The patched VNC server, for use in other flakes. On Hyprland, use it with `vnc-follow-cursor`. See [how to set them up](using-patches.md#tigervnc). |
| `packages.x86_64-linux.vnc-follow-cursor` | Tells that server which monitor the cursor is on in Hyprland, so that the picture follows it. Only useful with `tigervnc`. |
| `packages.x86_64-linux.hyprlauncher-preview` | A build that only draws to an image, for [scripts/preview.sh](../scripts/preview.sh) |
| `formatter.x86_64-linux` | Makes `nix fmt` format the Nix files |

## Modules

- **[hosts/nixos/](../hosts/nixos)** has what is specific to this computer: disks, graphics, keyboard,
  security and remote access. It also creates the user and connects home-manager.
- **[home/red/](../home/red)** has what is specific to this user: programs, keys, and the apps that
  start at login.
- **[modules/nixos/](../modules/nixos)** and **[modules/home/](../modules/home)** have a file per
  program. Some programs need both halves. For Hyprland, for example, the system half installs it and
  the user half configures it.

A file does nothing until it is imported. To add a program, create its file and import it in
[hosts/nixos/default.nix](../hosts/nixos/default.nix) or
[home/red/default.nix](../home/red/default.nix).

### Values that modules receive

Besides the usual `config`, `lib` and `pkgs`, a module can ask for:

| Argument | Available in | Contents |
|---|---|---|
| `inputs` | All modules | The flake's inputs. Passed on by `specialArgs` and `extraSpecialArgs`. |
| `osConfig` | Home modules | The system configuration, for example to use the same Hyprland package |
| `dotfiles` | Home modules | The path of this repository, `~/.dotfiles`. Set by [dotfiles.nix](../modules/home/dotfiles.nix), which a module that uses it should import. |

Home modules use the system's `pkgs` (`useGlobalPkgs`), so settings such as `allowUnfree` apply to
both.

### Custom options

Two home modules have an option of their own. Both are set in
[hosts/nixos/default.nix](../hosts/nixos/default.nix), because monitors and sound devices belong to the
computer.

| Option | Declared in | Contents |
|---|---|---|
| `vnc.output` | [vnc.nix](../modules/home/vnc.nix) | The monitor that VNC shares until it knows which one the cursor is on |
| `easyEffects.settings` | [easyeffects.nix](../modules/home/easyeffects.nix) | The folder in this repository with the settings of Easy Effects. Without it, Easy Effects starts without effects and keeps its settings outside the repository. |

## Live files and built files

Most of the configuration is copied to the Nix store, so changes need a rebuild. Three directories are
used straight from `~/.dotfiles` instead, and apply when a file is saved:

- [hypr/](../hypr): the generated Hyprland configuration only loads `hypr/hyprland.lua` from here
- [quickshell/](../quickshell): `~/.config/quickshell` is a link to it
- [hosts/nixos/easyeffects/](../hosts/nixos/easyeffects): `~/.config/easyeffects/db` is a link to it. Here
  it is Easy Effects that writes the files, so changes made in its window show up in `git status`.

This is why the repository has to be at `~/.dotfiles`. It also means that a rollback does not revert
these directories; use git for that.

### Settings of Easy Effects

Git ignores one file in that directory, `easyeffectsrc`, because it also holds the window size and the last
open page, and so changes with every use. It is needed to make other programs quieter during calls. On a new
installation, create `hosts/nixos/easyeffects/easyeffectsrc` before Easy Effects starts, which it does at
login:

```ini
[EffectsPipelines]
processAllInputs=false
[StreamInputs]
plugins=rnnoise#0
[StreamOutputs]
blocklist=WEBRTC VoiceEngine,voice-chat-output
plugins=equalizer#0,compressor#0
```

[modules/home/easyeffects.nix](../modules/home/easyeffects.nix) explains what these lines do, and which
settings of the compressor to leave alone.

## What a rebuild does

`nr` runs [scripts/rebuild.sh](../scripts/rebuild.sh), which calls
`nixos-rebuild switch --flake ~/.dotfiles#nixos --sudo`:

1. Nix evaluates the flake as your user. It only sees files that git knows about, so run `git add` on
   a new file first. The script warns about untracked ones.
2. It builds or downloads what is missing.
3. The result becomes a new generation and is activated as root. home-manager activates as part of
   this. A file in its way is renamed to `<name>.backup-<time>`. If files still stop it, run
   [scripts/fix-home-conflicts.sh](../scripts/fix-home-conflicts.sh).

Each generation records the git commit it was built from (`system.configurationRevision`). The boot
menu lists the last 10 generations, and those older than 14 days are deleted weekly.

`nr build` only checks that everything builds, and [scripts/check.sh](../scripts/check.sh) evaluates
without building.

## Updating

`update` runs [scripts/update.sh](../scripts/update.sh). It updates `flake.lock`, builds, shows which
packages change, and asks before switching. If the build fails or you say no, it puts the old
`flake.lock` back. Otherwise it also updates the Rust toolchains, which rustup keeps outside the flake.
Commit `flake.lock` after a successful update. `nu` only updates `flake.lock`, without building.

The [patches](patches.md) are the most likely reason for a failed build after an update.
