{ ... }:
{
  # Metabase dashboards for ~/src/siigna/realestate on :3001 (LAN + tailnet), next to its Caddy site on :3000.
  # Reads the project's DuckDB file through MotherDuck's DuckDB driver. The service is a DynamicUser
  # and /home/siigna is 0700, so only the database directory is bind-mounted in, read-only, at /data.
  flake.modules.nixos.metabase =
    { pkgs, ... }:
    let
      port = 3001;
      dbDir = "/home/siigna/src/siigna/realestate/esmervidence/sources/realestate";
      # 1.5.5.0: DuckDB 1.5.5 (matches the writer) and the Metabase v63 connection-pool fix
      duckdbDriver = pkgs.fetchurl {
        url = "https://github.com/motherduckdb/metabase_duckdb_driver/releases/download/1.5.5.0/duckdb.metabase-driver.jar";
        hash = "sha256-R6DUHKUv+Cps54sMUrK9tYsyCUQF5EZzTO/ETrHdvQc=";
      };
    in
    {
      services.metabase = {
        enable = true;
        listen.ip = "0.0.0.0";
        listen.port = port;
        openFirewall = true;
      };
      # DuckDB autoloads extensions (icu, for the TimeZone Metabase sets) into ~/.duckdb; the DynamicUser
      # has no home, so point it at the writable state directory.
      systemd.services.metabase.environment = {
        HOME = "/var/lib/metabase";
        # DuckDB extensions are generic-Linux .so files needing libstdc++, which the JVM doesn't load
        LD_LIBRARY_PATH = "${pkgs.stdenv.cc.cc.lib}/lib";
      };
      systemd.services.metabase.serviceConfig = {
        BindReadOnlyPaths = [ "${dbDir}:/data" ];
        # MB_PLUGINS_DIR is /var/lib/metabase/plugins (writable: Metabase unpacks its own drivers there too)
        ExecStartPre = [
          "${pkgs.coreutils}/bin/mkdir -p /var/lib/metabase/plugins"
          "${pkgs.coreutils}/bin/ln -sf ${duckdbDriver} /var/lib/metabase/plugins/duckdb.metabase-driver.jar"
        ];
      };
    };
}
