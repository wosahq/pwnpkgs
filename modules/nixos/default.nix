# Every module in this folder at once — the flake's `nixosModules.default`.
#
# Plain data, no module arguments: `imports` has to be knowable before the
# module fixpoint starts, so this reads the directory with builtins only.
let
  entries = builtins.readDir ./.;

  isModule = name: entries.${name} == "regular" && name != "default.nix";
in
{
  imports = map (name: ./. + "/${name}") (builtins.filter isModule (builtins.attrNames entries));
}
