{ pkgs, ... }:
{
  imports = [
    ./nixos.nix
    ../modules/homelab
  ];
  hostclasses = [ "server" ];

  environment = {
    systemPackages = with pkgs; [
      strace
      lsof
      tcpdump
      mtr
    ];
  };

  services.tailscale = {
    useRoutingFeatures = "server";
    extraSetFlags = [ "--advertise-exit-node" ];
  };

  services.earlyoom.enable = true;

  nix = {
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
    optimise = {
      automatic = true;
      dates = [ "weekly" ];
    };
  };
}
