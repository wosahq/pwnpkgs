# Non-flake entry point, for `nix-build -A capy` or a channels-based config:
#
#   (import (fetchTarball "https://github.com/wosahq/pwnpkgs/archive/main.tar.gz") { }).capy
{
  pkgs ? import <nixpkgs> { config.allowUnfree = true; },
}:
import ./pkgs pkgs
