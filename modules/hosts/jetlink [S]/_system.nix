# system-manager module for the jetlink Jetson. The leading underscore keeps import-tree from
# loading it as a flake-parts module; flake-parts.nix passes it to makeSystemConfig.
{ inputs, pkgs, ... }:
let
  led = inputs.jetlink-status.packages.aarch64-linux.jetlink-led;
in
{
  nixpkgs.hostPlatform = "aarch64-linux";

  # Ubuntu owns users and groups here; don't let userborn touch /etc/passwd.
  services.userborn.enable = false;

  environment.systemPackages = [ led ];

  # Status LED: the case's power-button LED on header pin 29 (+30 GND). The jetlink web page
  # password lives outside the store, in /etc/jetlink-led.conf (PASSWORD=..., root 0600).
  systemd.services.jetlink-led = {
    description = "jetlink status LED (header pin 29)";
    after = [ "jetlink-server.service" ];
    wantedBy = [ "system-manager.target" ];
    unitConfig.ConditionPathExists = "/etc/jetlink-led.conf";
    serviceConfig = {
      # one LED on pin 29; drop --single for a red/green LED on pins 29 (green) + 31 (red)
      ExecStart = "${led}/bin/jetlink-led --single";
      Restart = "always";
      RestartSec = 3;
    };
  };

  # jetlink deep-sleeps the Jetson ~2 min after boot with no comma ("Always on"). At home that makes
  # it unreachable, so hold jetlink's own awake lock (the one `jetlink caffeinate` takes: shared flock
  # on /run/jetlink-awake.lock) while NetworkManager's active connection is home-wifi. Anywhere else
  # (the car, on the b0xphone hotspot) it sleeps as jetlink intends.
  systemd.services.jetlink-home-awake = {
    description = "Keep the Jetson awake while on home Wi-Fi";
    after = [ "jetlink-server.service" "NetworkManager.service" ];
    wantedBy = [ "system-manager.target" ];
    path = [ pkgs.util-linux pkgs.coreutils pkgs.gnugrep ];
    script = ''
      home() { /usr/bin/nmcli -t -f NAME connection show --active | grep -qx home-wifi; }
      while :; do
        if home && [ -e /run/jetlink-awake.lock ]; then
          exec 9</run/jetlink-awake.lock
          flock --shared 9
          echo "on home-wifi: holding the Jetson awake"
          while home; do sleep 15 9<&-; done
          exec 9<&-
          echo "left home-wifi: letting it sleep"
        fi
        sleep 15
      done
    '';
    serviceConfig = {
      Restart = "always";
      RestartSec = 5;
    };
  };
}
