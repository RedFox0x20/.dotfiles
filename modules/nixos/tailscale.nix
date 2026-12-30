{
  # Sign in once with `tailscale up --operator=red --advertise-exit-node`; the
  # login is kept in /var/lib/tailscale. Then allow the exit node once in the
  # admin console: Machines > this computer > Edit route settings.
  services.tailscale = {
    enable = true;
    openFirewall = true;
    # Use other exit nodes and be one: the latter turns on IP forwarding
    useRoutingFeatures = "both";
    extraSetFlags = [
      "--operator=red"
      # Offer this computer's internet connection to other Tailscale devices
      "--advertise-exit-node"
    ];
  };
}
