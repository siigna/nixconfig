{ ... }:
{
  # Nightly off-site backup of the realestate box to S3 (bucket + write-only IAM user in
  # ~/src/siigna/aws/siigna-net/backup.tf; versioned, so every night's copy is kept 180 days):
  #   realestate.bundle  git bundle of the repo: every snapshot and listing pull ever committed
  #   metabase.db.mv.db  Metabase's app DB (users, settings, Metabot key), copied while running (H2; a
  #                      restore may need Metabase's own recovery, but dashboards rebuild from setup.py)
  #   alerts-state.json  what Telegram alerts last reported
  #   legacy-images/     the 2025 scrape's photos (4.7 GB, untracked), Glacier Instant Retrieval
  # Credentials: /var/lib/realestate-backup/credentials (root 0600, made by hand; see backup.tf).
  flake.modules.nixos.realestate-backup =
    { pkgs, ... }:
    let
      repo = "/home/siigna/src/siigna/realestate";
      bucket = "s3://siigna-realestate-backup-216861048949";
    in
    {
      systemd.services.realestate-backup = {
        description = "realestate off-site backup to S3";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = [ pkgs.awscli2 pkgs.git pkgs.coreutils ];
        environment = {
          AWS_SHARED_CREDENTIALS_FILE = "/var/lib/realestate-backup/credentials";
          AWS_DEFAULT_REGION = "us-east-1";
        };
        script = ''
          set -euo pipefail
          tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
          git config --global --add safe.directory ${repo}
          git -C ${repo} bundle create "$tmp/realestate.bundle" --all
          git -C ${repo} bundle verify "$tmp/realestate.bundle" >/dev/null
          aws s3 cp --no-progress "$tmp/realestate.bundle" ${bucket}/realestate.bundle
          aws s3 cp --no-progress /var/lib/metabase/metabase.db.mv.db ${bucket}/metabase.db.mv.db
          if [ -f /var/lib/realestate-alerts/state.json ]; then
            aws s3 cp --no-progress /var/lib/realestate-alerts/state.json ${bucket}/alerts-state.json
          fi
          aws s3 sync --no-progress --size-only --storage-class GLACIER_IR ${repo}/esmeraldaScrape/images ${bucket}/legacy-images
        '';
        serviceConfig = {
          Type = "oneshot";
          Nice = 15;
          IOSchedulingClass = "idle";
          Environment = "HOME=/var/lib/realestate-backup";
        };
      };
      systemd.timers.realestate-backup = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "*-*-* 03:30:00";
          RandomizedDelaySec = "20m";
          Persistent = true;
        };
      };
    };
}
