{ ... }:
{
  # Scheduled refreshes of ~/src/siigna/realestate, run as siigna in the repo's own dev shell:
  #   weekly  (Mon 06:00): RentCast listings (~2 paid API requests), DuckDB + web map rebuild, commit listings
  #   monthly (1st 01:00): both county scrapes (~5 h, polite delays), GIS layers, rebuild, commit snapshots
  # Each ends with a Metabase restart (it holds the replaced DB file open). A shared flock keeps the two from
  # rebuilding the DB at the same time when the 1st falls on a Monday.
  flake.modules.nixos.realestate-refresh =
    { config, pkgs, ... }:
    let
      repo = "/home/siigna/src/siigna/realestate";
      job = target: timeout: {
        description = "realestate ${target} refresh";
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
          WorkingDirectory = repo;
          ExecStart = "${pkgs.util-linux}/bin/flock ${repo}/data/jobs/refresh.lock ${config.nix.package}/bin/nix develop --command make ${target}";
          # + runs as root
          ExecStartPost = "+${pkgs.systemd}/bin/systemctl restart metabase.service";
          Nice = 10;
          TimeoutStartSec = timeout;
        };
      };
      timer = calendar: {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = calendar;
          RandomizedDelaySec = "30m";
          Persistent = true; # catch up after the box was off
        };
      };
    in
    {
      systemd.services.realestate-weekly = job "weekly" "2h";
      systemd.timers.realestate-weekly = timer "Mon *-*-* 06:00:00";
      systemd.services.realestate-monthly = job "monthly" "12h";
      systemd.timers.realestate-monthly = timer "*-*-01 01:00:00";
    };
}
