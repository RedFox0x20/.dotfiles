{
  # Sign in once with `tailscale up`; the login is kept in /var/lib/tailscale.
  services.tailscale = {
    enable = true;
    openFirewall = true;
    useRoutingFeatures = "client";
    extraSetFlags = [ "--operator=red" ];
  };
}
