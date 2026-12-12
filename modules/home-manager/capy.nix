# programs.capy — desktop client for Capy (https://capy.ai).
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.capy;
in
{
  options.programs.capy = {
    enable = lib.mkEnableOption "capy, the desktop client for running AI coding agents in the cloud";

    package = lib.mkOption {
      type = lib.types.package;
      default =
        pkgs.capy
          or (throw "programs.capy.package: pkgs.capy is missing. Add pwnpkgs.overlays.default to nixpkgs.overlays, or set programs.capy.package by hand.");
      defaultText = lib.literalExpression "pkgs.capy";
      description = ''
        The capy package to install. Taken from pwnpkgs' overlay by default, so
        it builds against your nixpkgs and honours your unfree policy.
      '';
    };

    autostart = lib.mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = ''
        Start capy at login, by installing its own desktop entry into
        {file}`~/.config/autostart`. A paired machine is reachable only while
        the app is running and signed in, so an always-on box wants this.

        Leave it off to use the app's own "open at login" toggle instead: this
        writes the file as a read-only store symlink, which the app then can't
        turn off by itself.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    xdg.configFile."autostart/capy.desktop" = lib.mkIf cfg.autostart {
      source = "${cfg.package}/share/applications/capy.desktop";
    };
  };
}
