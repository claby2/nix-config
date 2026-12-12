{
  lib,
  pkgs,
  config,
  inputs,
  ...
}:
let
  cfg = config.home.claby2;
in
{
  options.home.claby2 = {
    enable = lib.mkEnableOption "claby2 home";
    homeDirectory = lib.mkOption { type = lib.types.str; };
    nixConfigDirectory = lib.mkOption { type = lib.types.str; };
  };

  config = lib.mkIf cfg.enable {
    home-manager.users.claby2 =
      { config, ... }:
      {
        home = {
          username = "claby2";
          inherit (cfg) homeDirectory;

          packages = with pkgs; [
            gnupg
            ripgrep
            neovim
            gcc
            nixfmt
            nil
            fzf
            jq
            tokei
            prettier
            inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
            inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.opencode
            inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi
            herdr
            uv
            delta
            pyright
            yapf
            ruff
            mutagen
            nodejs # Need node so copilot works (via nvim)... and other stuff I guess.
            comma
            nh
            nix-output-monitor
            clang-tools
            ccls
            stylua
            tree-sitter # Needed by nvim-treesitter (main branch) to build parsers
            ollama
            tmux
          ];

          file = {
            ".zshrc".source = config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/zsh/zshrc";
            ".local/bin".source = config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/scripts";
          };

          stateVersion = "25.05";
        };
        xdg.configFile = {
          "hladmin".source = config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/hladmin";
          "nvim".source = config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/nvim";
          "rift".source = config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/rift";
          "kitty".source = config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/kitty";
          "herdr/config.toml".source =
            config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/herdr/config.toml";
          "qtile".source = config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/qtile";
          "fuzzel".source = config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/fuzzel";
          "mako".source = config.lib.file.mkOutOfStoreSymlink "${cfg.nixConfigDirectory}/apps/mako";
        };

        programs.git = {
          enable = true;
          settings = {
            user.name = "Edward Wibowo";
            user.email = "wibow9770@gmail.com";
            init.defaultBranch = "main";
            credential.helper =
              if pkgs.stdenv.hostPlatform.isDarwin then "osxkeychain" else "cache --timeout=3600";
            commit.gpgsign = true;
          };
          signing = {
            key = "5F7198C07D80B3B6815D687B194285BC07FDC3DA";
          };
        };

        services.gpg-agent = {
          enable = true;
          pinentry.package = pkgs.pinentry-curses;
        };
      };
  };
}
