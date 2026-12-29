{
  # No editing of boot options, which would give a root shell without a password
  boot.loader.systemd-boot.editor = false;

  boot.kernel.sysctl = {
    "kernel.dmesg_restrict" = 1; # kernel log for admins only
    "kernel.kptr_restrict" = 2; # hide kernel addresses
    "kernel.yama.ptrace_scope" = 1; # programs may only debug their children
  };

  # Memory-safe sudo, for wheel only
  security.sudo.enable = false;
  security.sudo-rs = {
    enable = true;
    execWheelOnly = true;
  };
  nix.settings.allowed-users = [ "@wheel" ];

  # Incoming connections are blocked by default. Services open their own ports:
  # Tailscale (UDP 41641) and Avahi (UDP 5353). SSH and VNC are in
  # remote-access.nix.
  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    allowPing = false;
  };

  # Encrypt DNS when the server supports it
  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNSOverTLS = "opportunistic";
      # Avahi looks up .local names (default.nix). LLMNR is off because any device
      # on the network can fake its answers.
      MulticastDNS = false;
      LLMNR = false;
    };
  };

  # From https://api.github.com/meta
  programs.ssh.knownHosts = {
    "github.com/ed25519" = {
      hostNames = [ "github.com" ];
      publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
    };
    "github.com/ecdsa" = {
      hostNames = [ "github.com" ];
      publicKey = "ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBEmKSENjQEezOmxkZMy7opKgwFB9nkt5YRrYMjNuG5N87uRgg6CLrbo5wAdT/y6v0mKV0U2w0WZ2YB/++Tpockg=";
    };
    "github.com/rsa" = {
      hostNames = [ "github.com" ];
      publicKey = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQCj7ndNxQowgcQnjshcLrqPEiiphnt+VTTvDP6mHBL9j1aNUkY4Ue1gvwnGLVlOhGeYrnZaMgRK6+PKCUXaDbC7qtbW8gIkhL7aGCsOr/C56SJMy/BCZfxd1nWzAOxSDPgVsmerOBYfNqltV9/hWCqBywINIR+5dIg6JTJ72pcEpEjcYgXkE2YEFXV1JHnsKgbLWNlhScqb2UmyRkQyytRLtL+38TGxkxCflmO+5Z8CSSNY7GidjMIZ7Q4zMjA2n1nGrlTDkzwDCsw+wqFPGQA179cnfGWOWRVruj16z6XyvxvjJwbz0wQZ75XK5tKSb7FNyeIEs4TT4jk+S4dhPeAUC5y+bDYirYgM4GC7uEnztnZyaVWQ7B381AK4Qdrwt51ZqExKbQpTUNn+EjqoTwvqNj4kqx5QUCI0ThS/YkOxJCXmPUWZbhjpCg56i+2aB6CmK2JGhn57K5mj0MNdBXA4/WnwH6XoPWJzK5Nyu2zB3nAZp+S5hpQs+p1vN1/wsjk=";
    };
  };
}
