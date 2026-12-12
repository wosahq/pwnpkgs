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
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
  };
}
