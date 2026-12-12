{
  description = "pwnwriter's nix packages — the ones that don't live in nixpkgs";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      # Only for this flake's own outputs. Consumers take `overlays.default`
      # instead and build against their nixpkgs, with their unfree policy.
      pkgsFor = lib.genAttrs systems (
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
          overlays = [ self.overlays.default ];
        }
      );

      forAllSystems = fn: lib.genAttrs systems (system: fn pkgsFor.${system});

      # Hide what a platform can't build, so `nix flake show` and `nix flake
      # check` stay honest everywhere instead of erroring on meta.platforms.
      availableOn =
        pkgs:
        lib.filterAttrs (
          _: drv: (builtins.tryEval (lib.meta.availableOn pkgs.stdenv.hostPlatform drv)).value
        ) (import ./pkgs pkgs);
    in
    {
      overlays.default = final: _prev: import ./pkgs final;

      packages = forAllSystems availableOn;
      checks = forAllSystems availableOn;

      formatter = forAllSystems (pkgs: pkgs.nixfmt-tree);

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShellNoCC {
          packages = with pkgs; [
            nix-init
            nix-update
            nixfmt-rfc-style
            nurl
          ];
        };
      });
    };
}
