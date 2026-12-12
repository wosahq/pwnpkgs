{
  description = "pwnwriter's nix packages and home-manager modules — the ones that don't live in nixpkgs";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    # Only to eval-check the modules in `nix flake check`; consumers import
    # them into their own home-manager.
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
    }:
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
      availableFor =
        pkgs: drv: (builtins.tryEval (lib.meta.availableOn pkgs.stdenv.hostPlatform drv)).value;

      availableOn = pkgs: lib.filterAttrs (_: availableFor pkgs) (import ./pkgs pkgs);

      moduleDir = ./modules/home-manager;

      # <name>.nix next to modules/home-manager/default.nix -> homeModules.<name>
      moduleNames = map (lib.removeSuffix ".nix") (
        lib.attrNames (
          lib.filterAttrs (name: type: type == "regular" && name != "default.nix") (
            builtins.readDir moduleDir
          )
        )
      );

      # One home-manager config with every module enabled, built as a check, so
      # a typo in an option fails here instead of on the next rebuild. Linux
      # only: the stub home.homeDirectory below isn't a darwin path.
      moduleChecks =
        pkgs:
        lib.optionalAttrs
          (
            pkgs.stdenv.hostPlatform.isLinux
            && lib.all (availableFor pkgs) (lib.attrValues (import ./pkgs pkgs))
          )
          {
            home-modules =
              (home-manager.lib.homeManagerConfiguration {
                inherit pkgs;
                modules = [
                  self.homeModules.default
                  {
                    home = {
                      username = "ci";
                      homeDirectory = "/home/ci";
                      stateVersion = "24.11";
                    };
                    programs.capy.enable = true;
                  }
                ];
              }).activationPackage;
          };
    in
    {
      overlays.default = final: _prev: import ./pkgs final;

      homeModules = lib.genAttrs moduleNames (name: moduleDir + "/${name}.nix") // {
        default = moduleDir;
      };

      # The name home-manager used before 24.11, for configs that still say it.
      homeManagerModules = self.homeModules;

      packages = forAllSystems availableOn;

      checks = forAllSystems (pkgs: availableOn pkgs // moduleChecks pkgs);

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
