<h1 align="center">pwnpkgs</h1>

<p align="center">
  Nix packages I maintain that aren't in <a href="https://github.com/NixOS/nixpkgs">nixpkgs</a>,
  plus the modules that configure them.
</p>

```mermaid
flowchart LR
    pkg["pkgs/by-name/ca/capy"] -- "overlays.default" --> np["your nixpkgs<br/>pkgs.capy"]
    np --> hm["modules/home-manager<br/>programs.capy"]
    np --> nx["modules/nixos<br/>programs.capy"]
    hm -- "homeModules.capy" --> cfg(["your config"])
    nx -- "nixosModules.capy" --> cfg
    eyo["eyo's own repo"] -- "homeModules.eyo (re-export)" --> cfg
```

| | Package | Home Manager | NixOS | What it is |
|:--|:--|:--|:--|:--|
| 🦫 | `capy` | `programs.capy` | `programs.capy` | Desktop client for [Capy](https://capy.ai), for running AI coding agents in the cloud — and on machines you already own |
| 👀 | — | `programs.eyo` | — | [eyo](https://github.com/pwnwriter/eyo): `ls` with previews, jumps, `Ctrl+R` and `.envrc` loading. Module re-exported from its own repo[^reexport] |

[^reexport]: `programs.eyo` tracks eyo's CLI flags, so it stays in eyo's repo
where the two change together. pwnpkgs re-exports it only so a config needs
one input instead of two.

## Layout

```
pkgs/by-name/<first two letters>/<name>/package.nix   packages, nixpkgs layout
modules/home-manager/<name>.nix                       programs.<name>, user
modules/nixos/<name>.nix                              programs.<name>, system
```

> [!NOTE]
> The package tree is shaped like nixpkgs on purpose: promoting one upstream is
> a `cp -r` into `nixpkgs/pkgs/by-name`, with nothing in the expression to
> change. Nothing needs registering in either tree — the flake walks both.

## Use it

```nix
# flake.nix
{
  inputs.pwnpkgs = {
    url = "github:wosahq/pwnpkgs";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

```nix
# NixOS or nix-darwin
{
  nixpkgs.overlays = [ inputs.pwnpkgs.overlays.default ];
  imports = [ inputs.pwnpkgs.nixosModules.default ];

  programs.capy.enable = true;
}
```

```nix
# home-manager
{
  imports = [ inputs.pwnpkgs.homeModules.default ]; # or .capy / .eyo, one at a time

  programs.capy.enable = true;
}
```

Every module takes its package from the overlay rather than from this flake's
own `packages`, so there's one nixpkgs in play, `useGlobalPkgs = true` works,
and your own unfree policy decides. Or skip the config entirely:

```console
nix run github:wosahq/pwnpkgs#capy
```

## capy on NixOS

> [!IMPORTANT]
> Pairing a machine is interactive. A machine becomes available to threads by
> having the app **running and signed in** on it, so no module can do that
> part — `programs.capy.autostart = true` (home-manager) is as close as it
> gets, and an always-on box wants it.

<details>
<summary><b>Why the NixOS module touches <code>/usr/bin</code></b></summary>

capy's bundled `drive-fuse` helper mounts your cloud drive through FUSE, and
the app preflights it by looking for a root-owned **setuid** `fusermount3` in

```
/usr/bin/fusermount3   /bin/fusermount3   /usr/local/bin/fusermount3
```

and nowhere else. All three are absent on NixOS, which keeps the wrapper in
`/run/wrappers/bin`, so the mount fails with *No setuid root fusermount3*. It
also wants `user_allow_other` in `/etc/fuse.conf`, which NixOS ships
commented out.

`programs.capy.driveMount.enable` (default `true`) fixes both: it turns on
`programs.fuse` with `userAllowOther`, and symlinks `/usr/bin/fusermount3` at
the wrapper via `systemd.tmpfiles`. The probe reads the mode *through* the
link — the same way capy's own image build checks it with `test -u` — so a
symlink is enough.[^stat]

Don't want a path outside the store? Set
`programs.capy.driveMount.fusermountCompat = false` and lose the drive mount,
or `programs.capy.driveMount.enable = false` to leave FUSE alone entirely.

[^stat]: It satisfies `stat` (which follows links), not `lstat`. If a future
capy release switches to `lstat`, the symlink stops being enough and this
wants a bind mount instead.

</details>

## Hack on it

<details>
<summary><b>Add a package</b></summary>

```console
nix develop                       # nurl, nix-init, nix-update, nixfmt
mkdir -p pkgs/by-name/fo/foo
nix-init pkgs/by-name/fo/foo/package.nix
git add pkgs/by-name/fo/foo       # flakes only see tracked files
nix build .#foo
```

</details>

<details>
<summary><b>Add a module</b></summary>

Drop it in `modules/home-manager/<name>.nix` or `modules/nixos/<name>.nix`;
`<kind>Modules.<name>` and `<kind>Modules.default` pick it up. Default the
package option to the overlay's copy, so a missing overlay says so in words:

```nix
package = lib.mkOption {
  type = lib.types.package;
  default = pkgs.foo or (throw "programs.foo.package: pkgs.foo is missing. Add pwnpkgs.overlays.default to nixpkgs.overlays.");
  defaultText = lib.literalExpression "pkgs.foo";
};
```

Then enable it in `moduleChecks` in `flake.nix`, so the checks below cover it.

</details>

<details>
<summary><b>Bump a version</b></summary>

```console
nix-update --flake capy
```

</details>

## Check it

```console
nix flake check
```

- [x] every package this platform supports, built
- [x] `home-modules` — a home-manager config with every module on, activation package built
- [x] `nixos-modules` — a NixOS system with every module on, evaluated (not built)
- [x] `nix fmt` is clean (enforced in CI)

> [!TIP]
> `nix flake show` lists what each system actually gets: packages a platform
> can't build are filtered out of `packages` and `checks`, so there's no
> pretending `capy` exists on `x86_64-darwin`.
