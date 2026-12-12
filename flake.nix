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

    # programs.eyo lives next to the CLI flags it drives, in eyo's own repo;
    # re-exported below so a config needs only this flake as an input.
    eyo = {
      url = "github:pwnwriter/eyo";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      eyo,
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

      # <dir>/<name>.nix -> { <name> = that file; default = the whole folder; }
      modulesFrom =
        dir:
        let
          names = map (lib.removeSuffix ".nix") (
            lib.attrNames (
              lib.filterAttrs (name: type: type == "regular" && name != "default.nix") (builtins.readDir dir)
            )
          );
        in
        lib.genAttrs names (name: dir + "/${name}.nix") // { default = dir; };

      # Module checks, so a typo in an option fails in `nix flake check`
      # instead of on the next rebuild. Linux only: the stub homeDirectory
      # isn't a darwin path, and the NixOS modules are linux by definition.
      moduleChecks =
        pkgs:
        lib.optionalAttrs
          (
            pkgs.stdenv.hostPlatform.isLinux
            && lib.all (availableFor pkgs) (lib.attrValues (import ./pkgs pkgs))
          )
          {
            # Built: the activation package is what a rebuild would install.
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
                    programs.eyo.enable = true;
                    programs.capy.autostart = true;
                  }
                ];
              }).activationPackage;

            # Evaluated only: forcing the system's drvPath runs the whole
            # module system, which is what we want checked, without building a
            # NixOS system to find out.
            nixos-modules = pkgs.writeText "nixos-modules-eval" (
              builtins.unsafeDiscardStringContext
                (nixpkgs.lib.nixosSystem {
                  modules = [
                    self.nixosModules.default
                    {
                      nixpkgs = {
                        hostPlatform = pkgs.stdenv.hostPlatform.system;
                        config.allowUnfree = true;
                        overlays = [ self.overlays.default ];
                      };
                      boot.loader.grub.enable = false;
                      fileSystems."/" = {
                        device = "/dev/null";
                        fsType = "ext4";
                      };
                      system.stateVersion = "24.11";
                      programs.capy.enable = true;
                    }
                  ];
                }).config.system.build.toplevel.drvPath
            );
          };
    in
    {
      overlays.default = final: _prev: import ./pkgs final;

      nixosModules = modulesFrom ./modules/nixos;

      homeModules = modulesFrom ./modules/home-manager // {
        # Owned by eyo's repo, re-exported: one input for a config to take,
        # and one copy of the options, kept in step with the binary there.
        eyo = eyo.homeModules.default;

        default = {
          imports = [
            ./modules/home-manager
            eyo.homeModules.default
          ];
        };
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
