# pwnpkgs

Nix packages I maintain that aren't in [nixpkgs] — mostly unfree desktop apps
and things still waiting on an upstream PR.

The tree is shaped like nixpkgs on purpose:

```
pkgs/by-name/<first two letters>/<name>/package.nix
```

so promoting a package upstream is a `cp -r` into `nixpkgs/pkgs/by-name`, and
nothing in the expression has to change.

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

Or straight from the flake's own (unfree-allowing) nixpkgs:

```console
nix run github:wosahq/pwnpkgs#capy
nix profile install github:wosahq/pwnpkgs#capy
```

## Packages

| Package | Description |
| ------- | ----------- |
| `capy`  | Desktop client for [Capy](https://capy.ai), a platform for running AI coding agents in the cloud |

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

## Bump a version

```console
nix-shell -p nix-update --run 'nix-update --flake capy'
```

## Check everything

```console
nix flake check          # builds every package that this platform supports
nix flake show
```

[nixpkgs]: https://github.com/NixOS/nixpkgs
