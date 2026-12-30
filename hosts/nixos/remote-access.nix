# SSH, reachable from the local network and Tailscale, and VNC, from Tailscale
# only. The VNC server runs in the desktop session (modules/home/vnc.nix).
{ lib, ... }:

let
  # The home network. Change this if the router uses another range.
  lan = "192.168.1.0/24";
  # The network cards that connect to it: cable and Wi-Fi. Leaves out networks of
  # containers and virtual machines, which can use the same range.
  lanInterfaces = [
    "enp10s0"
    "wlo1"
  ];
  # Every Tailscale address
  tailnet = [
    "100.64.0.0/10"
    "fd7a:115c:a1e0::/48"
  ];
in
{
  # Checks the sender's address, not just the network card: connections that the
  # router forwards from the internet keep their public address, so they are
  # dropped, as is IPv6 from outside Tailscale.
  networking.firewall = {
    interfaces.tailscale0.allowedTCPPorts = [
      22 # SSH
      # VNC. Not from the local network: it takes the login password, without a
      # key as for SSH, so only devices signed in to Tailscale may try.
      5900
    ];
    extraInputRules = ''
      iifname { ${lib.concatStringsSep ", " lanInterfaces} } ip saddr ${lan} tcp dport 22 accept
    '';
  };

  services.openssh = {
    enable = true;
    openFirewall = false; # it would open the port to everyone
    authorizedKeysInHomedir = true; # ~/.ssh/authorized_keys, besides the keys below
    settings = {
      # Keys only
      AuthenticationMethods = "publickey";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      # Repeats the firewall's limits, in case that is ever off
      AllowUsers = map (network: "red@${network}") ([ lan ] ++ tailnet);
      MaxAuthTries = 3;
      LoginGraceTime = 30;
    };
  };

  # Exists while SSH is turned off in the bar (quickshell/SystemStatus.qml)
  systemd.services.sshd.unitConfig.ConditionPathExists =
    "!/home/red/.local/state/remote-access/ssh.off";

  # Public keys of the devices that may log in, one line each: the contents of
  # ~/.ssh/id_ed25519.pub on that device. Keys in ~/.ssh/authorized_keys on this
  # computer work too, without a rebuild.
  users.users.red.openssh.authorizedKeys.keys = [
  ];

  # Lets the VNC server check the login password
  security.pam.services.tigervnc = { };
}
