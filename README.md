# pwnpkgs

Nix packages I maintain that aren't in [nixpkgs] — mostly unfree desktop apps
and things still waiting on an upstream PR — plus the home-manager modules that
configure them.

```
pkgs/by-name/<first two letters>/<name>/package.nix   packages, nixpkgs layout
modules/home-manager/<name>.nix                       programs.<name> modules
```

The package tree is shaped like nixpkgs on purpose: promoting one upstream is a
`cp -r` into `nixpkgs/pkgs/by-name`, with nothing in the expression to change.

## Use it

As an overlay, so packages build against *your* nixpkgs and your unfree policy:

```nix
{
  inputs.pwnpkgs = {
    url = "github:wosahq/pwnpkgs";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

```nix
{
  nixpkgs.overlays = [ inputs.pwnpkgs.overlays.default ];
  environment.systemPackages = [ pkgs.capy ];
}
```

The modules take their package from that overlay, so they work under
`useGlobalPkgs = true` and never instantiate a second nixpkgs:

```nix
{
  imports = [ inputs.pwnpkgs.homeModules.default ]; # or .capy, one at a time
  programs.capy.enable = true;
}
```

Or straight from the flake's own (unfree-allowing) nixpkgs:

```console
nix run github:wosahq/pwnpkgs#capy
nix profile install github:wosahq/pwnpkgs#capy
```

## What's in here

| Package | Module          | Description |
| ------- | --------------- | ----------- |
| `capy`  | `programs.capy` | Desktop client for [Capy](https://capy.ai), a platform for running AI coding agents in the cloud |

## Add a package

```console
nix develop                       # nurl, nix-init, nix-update, nixfmt
mkdir -p pkgs/by-name/fo/foo
nix-init pkgs/by-name/fo/foo/package.nix
git add pkgs/by-name/fo/foo       # flakes only see tracked files
nix build .#foo
nix fmt
```

No registration step — `pkgs/default.nix` walks `by-name` and `callPackage`s
whatever it finds.

## Add a module

Drop `modules/home-manager/<name>.nix` in; `homeModules.<name>` and
`homeModules.default` pick it up, with no registration either. Default the
package option to the overlay's copy, so a missing overlay says so:

```nix
package = lib.mkOption {
  type = lib.types.package;
  default = pkgs.foo or (throw "programs.foo.package: pkgs.foo is missing. Add pwnpkgs.overlays.default to nixpkgs.overlays.");
  defaultText = lib.literalExpression "pkgs.foo";
};
```

Then enable it in the `home-modules` check in `flake.nix`, so `nix flake check`
evaluates the module and builds the activation package.

## Bump a version

```console
nix-shell -p nix-update --run 'nix-update --flake capy'
```

## Check everything

```console
nix flake check          # every package this platform supports, plus a
                         # home-manager config with every module enabled
nix flake show
```

[nixpkgs]: https://github.com/NixOS/nixpkgs
