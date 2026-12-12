# Every package under ./by-name, as one attrset.
#
# Both `overlays.default` and the flake's `packages` output come from here, so
# they can't drift apart. The layout mirrors nixpkgs
# (by-name/<first two letters of name>/<name>/package.nix), which keeps
# upstreaming a package a plain `cp -r` into nixpkgs/pkgs/by-name.
#
# Structure is built with builtins only, never `pkgs.lib`: as an overlay, the
# attribute *names* here have to be knowable without forcing the package set
# being constructed, or nixpkgs' fixpoint hits infinite recursion. Only the
# values (the callPackage calls) may touch `pkgs`.
pkgs:
let
  root = ./by-name;

  subdirs =
    path:
    let
      entries = builtins.readDir path;
    in
    builtins.filter (name: entries.${name} == "directory") (builtins.attrNames entries);

  package = shard: name: {
    inherit name;
    value = pkgs.callPackage (root + "/${shard}/${name}/package.nix") { };
  };
in
builtins.listToAttrs (
  builtins.concatMap (shard: map (package shard) (subdirs (root + "/${shard}"))) (subdirs root)
)
