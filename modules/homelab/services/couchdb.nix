{ config, lib, ... }:
let
  cfg = config.homelab.couchdb;
in
{
  options.homelab.couchdb = {
    enable = lib.mkEnableOption "couchdb";
    adminConfigFile = lib.mkOption {
      type = lib.types.path;
      description = ''
        ini file readable by the couchdb user, containing:

          [admins]
          admin = <password>
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.couchdb = {
      enable = true;
      extraConfigFiles = [ cfg.adminConfigFile ];
      extraConfig = {
        couchdb = {
          single_node = true;
          max_document_size = 50000000;
        };
        chttpd.enable_cors = true;
        cors = {
          origins = "app://obsidian.md,capacitor://localhost";
          credentials = true;
        };
      };
    };

    homelab.hosting.couchdb.vhost = {
      locations."/" = {
        proxyPass = "http://127.0.0.1:${toString config.services.couchdb.port}/";
        extraConfig = ''
          client_max_body_size 512M;
          proxy_buffering off;
          proxy_read_timeout 1h;
        '';
      };
    };
  };
}
