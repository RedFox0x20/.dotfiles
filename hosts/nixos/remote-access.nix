# SSH and VNC, reachable from the local network and Tailscale only. The VNC
# server runs in the desktop session (home/red/vnc.nix).
{ lib, ... }:

let
  # The home network. Change this if the router uses another range.
  lan = "192.168.1.0/24";
  # Every Tailscale address
  tailnet = [
    "100.64.0.0/10"
    "fd7a:115c:a1e0::/48"
  ];
  ports = [
    22 # SSH
    5900 # VNC
  ];
in
{
  # Checks the sender's address, not just the network card: connections that the
  # router forwards from the internet keep their public address, so they are
  # dropped, as is IPv6 from outside Tailscale.
  networking.firewall = {
    interfaces.tailscale0.allowedTCPPorts = ports;
    extraInputRules = ''
      ip saddr ${lan} tcp dport { ${lib.concatMapStringsSep ", " toString ports} } accept
    '';
  };

  services.openssh = {
    enable = true;
    openFirewall = false; # it would open the port to everyone
    authorizedKeysInHomedir = false; # only the keys listed below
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

  # Public keys of the devices that may log in, one line each: the contents of
  # ~/.ssh/id_ed25519.pub on that device. Nobody can log in while this is empty.
  users.users.red.openssh.authorizedKeys.keys = [
  ];

  # Lets the VNC server check the login password
  security.pam.services.tigervnc = { };
}
