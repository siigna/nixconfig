{ ... }:
{
  # Publishes the realestate dashboards at https://land.siigna.net without opening anything at home:
  # an SSH reverse tunnel from here to the relay (OpenTofu in ~/src/siigna/aws/siigna-net), whose
  # Caddy terminates HTTPS. On the relay, the key may only open these two forwards:
  #   relay 127.0.0.1:8080 -> here :3000 (web map, Caddy)    relay 127.0.0.1:8081 -> here :3001 (Metabase)
  # The key (/var/lib/land-tunnel/id_ed25519) was generated on this box; its public half is in relay.tf.
  # The relay's host key is pinned on first connect; after replacing the instance, delete
  # /var/lib/land-tunnel/known_hosts.
  flake.modules.nixos.land-tunnel =
    { pkgs, ... }:
    {
      users.users.land-tunnel = {
        isSystemUser = true;
        group = "land-tunnel";
        home = "/var/lib/land-tunnel";
      };
      users.groups.land-tunnel = { };
      systemd.tmpfiles.rules = [ "Z /var/lib/land-tunnel 0700 land-tunnel land-tunnel -" ];

      systemd.services.land-tunnel = {
        description = "SSH reverse tunnel to land.siigna.net";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          User = "land-tunnel";
          ExecStart = builtins.concatStringsSep " " [
            "${pkgs.openssh}/bin/ssh -N -T -4" # the relay is IPv4-only (and *.siigna.net has an AAAA wildcard)
            "-i /var/lib/land-tunnel/id_ed25519"
            "-o BatchMode=yes"
            "-o ExitOnForwardFailure=yes" # a forward that can't bind is a failure, not a silent half-tunnel
            "-o ServerAliveInterval=30 -o ServerAliveCountMax=3"
            "-o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/var/lib/land-tunnel/known_hosts"
            "-R 127.0.0.1:8080:127.0.0.1:3000"
            "-R 127.0.0.1:8081:127.0.0.1:3001"
            "tunnel@land.siigna.net"
          ];
          Restart = "always";
          RestartSec = 10;
          NoNewPrivileges = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ReadWritePaths = [ "/var/lib/land-tunnel" ];
        };
      };
    };
}
