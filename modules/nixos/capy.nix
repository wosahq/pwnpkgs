# programs.capy — Capy desktop on NixOS, plus the system-level bits a paired
# machine needs.
#
# Pairing itself is interactive: a machine becomes available to threads by
# having the app running and signed in on it (docs.capy.ai/machines), which no
# module can do. What a module *can* do is the part the app can't — give its
# bundled drive-fuse helper a FUSE setup it recognises.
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

    driveMount = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Set up FUSE for capy's drive mount: a setuid `fusermount3` and
          `user_allow_other` in {file}`/etc/fuse.conf`, which its bundled
          drive-fuse helper refuses to mount without.
        '';
      };

      fusermountCompat = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Symlink {file}`/usr/bin/fusermount3` at the NixOS setuid wrapper.

          capy looks for a root-owned setuid `fusermount3` in
          {file}`/usr/bin`, {file}`/bin` and {file}`/usr/local/bin` and nowhere
          else — all three absent on NixOS, which keeps it in
          {file}`/run/wrappers/bin` — and gives up with "No setuid root
          fusermount3". The symlink satisfies that probe without patching the
          app bundle; it reads the mode through the link, as capy's own image
          build does with `test -u`.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    programs.fuse = lib.mkIf cfg.driveMount.enable {
      enable = true;
      userAllowOther = true;
    };

    systemd.tmpfiles.rules = lib.mkIf (cfg.driveMount.enable && cfg.driveMount.fusermountCompat) [
      "d /usr/bin 0755 root root -"
      "L+ /usr/bin/fusermount3 - - - - /run/wrappers/bin/fusermount3"
    ];
  };
}
