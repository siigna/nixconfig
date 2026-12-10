{ ... }:
{
  # Scheduled refreshes of ~/src/siigna/realestate, run as siigna in the repo's own dev shell:
  #   weekly  (Mon 06:00): RentCast listings (~2 paid API requests), DuckDB + web map rebuild, commit listings
  #   monthly (1st 01:00): GIS layers, every Nevada county scrape in parallel (Elko ~13 h), rebuild, commit snapshots
  #   arizona (2nd 01:00): Arizona county shapes + scrapes (days: Cochise ~4), commit snapshots only; its own lock
  #     and no rebuild, so it never blocks weekly/monthly or writes the DB (the next weekly `make db` picks it up)
  # Each ends with a Metabase restart (it holds the replaced DB file open). A shared flock keeps the two from
  # rebuilding the DB at the same time when the 1st falls on a Monday. On success, realestate-alerts sends
  # what's new (listings, price cuts, tax deeds, delinquency, watchlist) through the Hermes/Leonard
  # Telegram bot: sandboxed (DynamicUser, repo read-only), its only secret is the bot token.
  flake.modules.nixos.realestate-refresh =
    { config, pkgs, ... }:
    let
      repo = "/home/siigna/src/siigna/realestate";
      python = pkgs.python3.withPackages (ps: [ ps.duckdb ps.requests ]);
      job = target: timeout: {
        description = "realestate ${target} refresh";
        onSuccess = [ "realestate-alerts.service" ];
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
      # long limits: Elko alone scrapes ~13 h, and weekly may wait on the shared lock while monthly runs
      systemd.services.realestate-weekly = job "weekly" "36h";
      systemd.timers.realestate-weekly = timer "Mon *-*-* 06:00:00";
      systemd.services.realestate-monthly = job "monthly" "36h";
      systemd.timers.realestate-monthly = timer "*-*-01 01:00:00";
      # The web map + notes API (`make serve`: Caddy :3000 and web/notes_api.py :3002), which the land-tunnel
      # relays; a tmux window before 2026-12-10, so a reboot (SteamOS kernel update) took the site down.
      systemd.services.realestate-site = {
        description = "realestate web map and notes API";
        wantedBy = [ "multi-user.target" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = [ config.nix.package pkgs.git pkgs.gnumake pkgs.bash pkgs.coreutils ];
        serviceConfig = {
          User = "siigna";
          WorkingDirectory = repo;
          ExecStart = "${config.nix.package}/bin/nix develop --command make serve";
          Restart = "always";
          RestartSec = 10;
        };
      };
      systemd.services.realestate-arizona = {
        description = "realestate Arizona county scrapes";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = [ config.nix.package pkgs.git pkgs.gnumake pkgs.bash pkgs.coreutils ];
        serviceConfig = {
          Type = "oneshot";
          User = "siigna";
          WorkingDirectory = repo;
          ExecStart = "${pkgs.util-linux}/bin/flock ${repo}/data/jobs/arizona.lock ${config.nix.package}/bin/nix develop --command make arizona";
          Nice = 10;
          TimeoutStartSec = "7d";
        };
      };
      systemd.timers.realestate-arizona = timer "*-*-02 01:00:00";
      systemd.services.realestate-alerts = {
        description = "realestate Telegram alerts";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        environment.HOME = "/tmp";
        serviceConfig = {
          Type = "oneshot";
          DynamicUser = true;
          StateDirectory = "realestate-alerts";
          EnvironmentFile = "/var/lib/hermes-secrets/env"; # TELEGRAM_BOT_TOKEN, TELEGRAM_ALLOWED_USERS
          BindReadOnlyPaths = [ "${repo}:/repo" ]; # /home/siigna is 0700
          ExecStart = "${python}/bin/python3 /repo/alerts/notify.py --db /repo/data/db/realestate.duckdb"
            + " --state /var/lib/realestate-alerts/state.json --config /repo/web/map/config.json";
        };
      };
    };
}
