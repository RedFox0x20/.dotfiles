# Using the patches in your own flake

You can use any of the [patches](patches.md) without the rest of this configuration. Pick one:

| You want | Do this |
|---|---|
| The whole patched launcher | Use the `hyprlauncher` package, as in the [example flake](../examples/hyprlauncher/flake.nix) |
| The whole patched VNC server | Use the `tigervnc` and `vnc-follow-cursor` packages together, [set up as below](#tigervnc) |
| Some patches, updated with `nix flake update` | [Add this repository as a source](#add-this-repository-as-a-source) |
| One patch that never changes | [Fetch a single file](#fetch-a-single-file), or copy it into your own repository |

## Which patches need others

Patches for the same program apply in the order below.

| Patch | Needs |
|---|---|
| `hyprlauncher/spacing.patch` | Nothing |
| `hyprlauncher/home.patch` | `spacing.patch`, and `hyprtoolkit/keys-without-text.patch` for the F1 to F3 keys |
| `hyprlauncher/all-apps.patch` | `spacing.patch` and `home.patch`, and `hyprtoolkit/keys-without-text.patch` for F1 and the page keys |
| `hyprtoolkit/textbox-padding.patch` | Nothing |
| `hyprtoolkit/keys-without-text.patch` | Nothing |
| `tigervnc/pointer-output.patch` | Nothing |
| `tigervnc/changing-screens.patch` | `pointer-output.patch` |
| `tigervnc/follow-pointer.patch` | `changing-screens.patch` |
| `tigervnc/lost-connection.patch` | Nothing |

Without `keys-without-text.patch` the launcher still builds, but those keys do nothing. The filters and
the list of all apps then only work with the mouse.

## Add this repository as a source

With `flake = false`, Nix only downloads the files. It ignores this flake's outputs and inputs, so
nothing else is added to your `flake.lock`.

```nix
inputs.redfox-patches = {
  url = "github:RedFox0x20/.dotfiles";
  flake = false;
};
```

Pass `inputs` to your modules, with `specialArgs = { inherit inputs; }` for NixOS or
`extraSpecialArgs` for home-manager. The examples below are NixOS modules. In home-manager, use
`home.packages` instead of `environment.systemPackages`.

### One patch

```nix
{ inputs, pkgs, ... }:

let
  patches = "${inputs.redfox-patches}/pkgs";
in
{
  environment.systemPackages = [
    (pkgs.hyprlauncher.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ "${patches}/hyprlauncher/spacing.patch" ];
    }))
  ];
}
```

### The home view and filters

The hyprtoolkit patches go on the library, which is then given to hyprlauncher with `override`:

```nix
{ inputs, pkgs, ... }:

let
  patches = "${inputs.redfox-patches}/pkgs";

  hyprtoolkit = pkgs.hyprtoolkit.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ "${patches}/hyprtoolkit/keys-without-text.patch" ];
  });

  hyprlauncher = (pkgs.hyprlauncher.override { inherit hyprtoolkit; }).overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      "${patches}/hyprlauncher/spacing.patch"
      "${patches}/hyprlauncher/home.patch"
    ];
  });
in
{
  environment.systemPackages = [ hyprlauncher ];
}
```

The home view also needs this in `~/.config/hypr/hyprlauncher.conf`:

    general {
      show_apps_on_open = 1
    }

For every launcher patch, built with your own nixpkgs, this is enough:

```nix
pkgs.callPackage "${inputs.redfox-patches}/pkgs/hyprlauncher" { }
```

### TigerVNC

This is for using a desktop with several monitors over VNC, from a viewer that shows one monitor at a
time. The picture follows the cursor from monitor to monitor. It takes two packages:

| Package | What it does |
|---|---|
| `tigervnc` | The patched server, `w0vncserver`. It shares one monitor, and can switch to another. |
| `vnc-follow-cursor` | Tells the server which monitor the cursor is on in Hyprland. It is a separate program, not a patch. |

**On Hyprland, use them together.** The server also works alone, but then the picture only switches
when you push the pointer against an edge in the viewer. It stays behind when the cursor moves in
another way, such as with a keyboard shortcut or the real mouse. `vnc-follow-cursor` does nothing useful
without the server.

Installing both is not enough: `W0VNCSERVER_FOLLOW_COMMAND` has to give the server the command to run.
This home-manager module does that, with every patch and built with your own nixpkgs:

```nix
{ inputs, lib, pkgs, ... }:

let
  patches = "${inputs.redfox-patches}/pkgs";
  tigervnc = pkgs.callPackage "${patches}/tigervnc" { };
  follow-cursor = pkgs.callPackage "${patches}/tigervnc/follow-cursor.nix" { };
in
{
  systemd.user.services.w0vncserver = {
    Unit.After = [ "graphical-session.target" ];
    Unit.PartOf = [ "graphical-session.target" ];
    Install.WantedBy = [ "graphical-session.target" ];
    Service = {
      Environment = [ "W0VNCSERVER_FOLLOW_COMMAND=${lib.getExe follow-cursor}" ];
      # Add your security options here, such as -SecurityTypes and -PasswordFile
      ExecStart = "${tigervnc}/bin/w0vncserver -rfbport=5900";
      Restart = "always";
    };
  };
}
```

- `Restart=always` is needed because the server exits when the monitor shown goes away.
- `follow-cursor.nix` is for Hyprland only, and needs `HYPRLAND_INSTANCE_SIGNATURE` in the environment of
  the systemd user session. For another compositor, give a command that prints the name of the monitor
  under the cursor each time it changes.
- The other [environment variables](patches.md#2-changing-screenspatch) are optional.
- The service used here, which checks the login password and locks the session, is in
  [modules/home/vnc.nix](../modules/home/vnc.nix).

Both packages are also outputs of this flake, built with its nixpkgs. Set them up in the same way.
For only some of the patches, use `overrideAttrs` as in [One patch](#one-patch).

## Fetch a single file

This needs no flake input. The commit in the address keeps the file from changing:

```nix
pkgs.tigervnc.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [
    (pkgs.fetchurl {
      url = "https://raw.githubusercontent.com/RedFox0x20/.dotfiles/09b711bc4f9d3767e2421c9f190dd40fc824fa7c/pkgs/tigervnc/lost-connection.patch";
      hash = "sha256-77Te4nQYX+CXQV1d2J/BedtOla1W8+LAw0z71oIbrzg=";
    })
  ];
})
```

For another patch or commit, get the hash with `nix store prefetch-file <address>`.

## Updating the patches

How to get a newer version depends on how you added the patches:

| You use | To update |
|---|---|
| A package of this flake, as in the example | `nix flake update hyprlauncher-patched` |
| This repository as a source | `nix flake update redfox-patches` |
| `fetchurl` | Put the new commit in the address, and replace the hash with the one from `nix store prefetch-file <address>` |
| A copied file | Download it again |

Run `nix flake update` in the directory of your flake, with the name you gave the input. If the address
of the input contains a commit, change the commit instead, as the update does not move it.

If you list the patches yourself, update all of those for the same program together, as they can build
on each other. Also check [which patches need others](#which-patches-need-others) for new ones, which
you have to add to your list.

Then rebuild with `home-manager switch --flake .` or `sudo nixos-rebuild switch --flake .`, and restart
the program, as a running copy stays on the old version.

## If a patch does not apply

The patches are made for the versions that this repository's `flake.lock` pins, listed under
[Maintaining the patches](patches.md#maintaining-the-patches). With another version of nixpkgs the
build can stop with `Hunk #1 FAILED`. You can then:

- compare versions with `nix eval --raw nixpkgs/nixos-26.11#hyprlauncher.version`, using your own branch
- pin `redfox-patches` to an older commit that matches your version, with
  `github:RedFox0x20/.dotfiles/<commit>`
- use the `hyprlauncher` package from the [example flake](../examples/hyprlauncher/flake.nix), which
  brings the nixpkgs it was made for
- [adapt the patch](patches.md#maintaining-the-patches)

Patched programs are compiled on your computer, as the public binary cache only has the originals.
