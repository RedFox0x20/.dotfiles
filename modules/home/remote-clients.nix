# Programs that connect to other computers, opened from the Tailscale panel of the bar
# (quickshell/TailscaleHosts.qml). SSH opens in kitty, and web pages in the browser.
{ pkgs, ... }:

{
  home.packages = with pkgs; [
    kdePackages.kio-extras # lets Dolphin open shared folders (smb://)
    remmina # RDP
    tigervnc # vncviewer
  ];
}
