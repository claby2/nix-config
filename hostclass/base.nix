# Base hostclass should be cross-platform!
{
  inputs,
  meta,
  pkgs,
  lib,
  config,
  ...
}:
{
  imports = [
    ../modules/home
  ];

  options.hostclasses = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ "base" ];
    description = "Ordered list of active hostclasses, most specific last.";
  };

  config = {

    nix.settings = {
      extra-trusted-users = [ "claby2" ];
      extra-substituters = [
        "https://claby2-nix-config.cachix.org"
        "https://cache.numtide.com"
      ];
      extra-trusted-public-keys = [
        "claby2-nix-config.cachix.org-1:cGFfRwVVrMfN8X5dfLMnRAYocHaqm+pc+5CnSPDMzOA="
        "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      ];
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };

    # Include the git commit hash (and also whether it was dirty at the time of
    # building) in the configuration revision. This shows up when running
    # `nixos-version --configuration-revision` on NixOS or `darwin-version
    # --configuration-revision` on darwin.
    system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or "unknown";
    nixpkgs.config.allowUnfree = true;

    # Trust the homelab CA (see meta/ca). On darwin this only reaches
    # Nix-built tools via NIX_SSL_CERT_FILE; macOS apps read the Keychain,
    # which needs a one-time manual `security add-trusted-cert`.
    security.pki.certificateFiles = [ meta.ca.root ];

    environment = {
      variables.HOSTCLASS = lib.last config.hostclasses; # LAST hostclass in list takes precedence
      systemPackages = with pkgs; [
        git
        vim
        wget
        htop
        tree
        inputs.agenix.packages."${stdenv.hostPlatform.system}".default
        inputs.hladmin.packages."${stdenv.hostPlatform.system}".default
      ];
      variables.EDITOR = "vim";
    };

    programs.zsh = {
      enable = true;
      enableCompletion = true;
    };

    services.tailscale.enable = true;

    home.claby2 = rec {
      enable = true;
      homeDirectory = config.users.users.claby2.home;
      nixConfigDirectory = "${homeDirectory}/nix-config";
    };
  };
}
