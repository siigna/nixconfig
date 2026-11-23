{ ... }:
{
  # Weekly refresh of ~/src/siigna/realestate: RentCast listings pull (~2 paid API requests), DuckDB + web map
  # rebuild and a commit of the new listings file (`make weekly`), then a Metabase restart so the dashboards
  # see the new DB file. Runs as siigna in the repo's own dev shell.
  flake.modules.nixos.realestate-weekly =
    { config, pkgs, ... }:
    {
      systemd.services.realestate-weekly = {
        description = "Weekly realestate listings refresh";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = [
          config.nix.package
          pkgs.git
          pkgs.gnumake
          pkgs.bash
          pkgs.coreutils
        ];
        serviceConfig = {
          Type = "oneshot";
          User = "siigna";
          WorkingDirectory = "/home/siigna/src/siigna/realestate";
          ExecStart = "${config.nix.package}/bin/nix develop --command make weekly";
          # + runs as root: Metabase holds the replaced DB file open until restarted
          ExecStartPost = "+${pkgs.systemd}/bin/systemctl restart metabase.service";
          Nice = 10;
          TimeoutStartSec = "2h";
        };
      };
      systemd.timers.realestate-weekly = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "Mon *-*-* 06:00:00";
          RandomizedDelaySec = "30m";
          Persistent = true; # catch up after the box was off
        };
      };
    };
}
