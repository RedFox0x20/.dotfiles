{ config, pkgs, ... }:

{
  boot.initrd.availableKernelModules = [
    "nvidia"
    "nvidia_modeset"
    "nvidia_uvm"
    "nvidia_drm"
  ];

  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.graphics = {
    enable = true;
    enable32Bit = true; # Steam and 32-bit games
  };

  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
    nvidiaSettings = true;
    powerManagement.enable = false;
    powerManagement.finegrained = false;
  };

  # Full clock speeds at all times, also when idle, which takes about 20 W more.
  # The mode only lasts while the program that chose it runs, hence a service.
  systemd.services.nvidia-performance = {
    description = "Maximum performance mode of the graphics card";
    wantedBy = [ "multi-user.target" ];
    # After a driver update, the running one still matches the loaded driver
    restartIfChanged = false;
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python3 ${./nvidia-performance.py} ${config.hardware.nvidia.package}/lib/libnvidia-ml.so.1";
      DynamicUser = true;
      Restart = "on-failure";
      RestartSec = 10;
    };
  };
}
