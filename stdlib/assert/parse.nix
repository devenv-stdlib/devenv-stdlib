# Config-file parsers for asserts (#305): Nix-native JSON/TOML, converter IFD
# for YAML (yq-go) and HCL (hcl2json), and format detection by extension.
#
# JSON and TOML parse natively; a malformed file raises Nix's own parse error
# (EvalError cannot be caught with tryEval), which the assert wraps with the
# config path as error context. Converters run in a derivation that always
# succeeds and writes either $out/json or $out/error, so a broken YAML/HCL
# file is a readable MSG-CFG-PARSE instead of an opaque IFD build failure.
{ lib }:
let
  json = file: builtins.fromJSON (builtins.readFile file);
  toml = file: builtins.fromTOML (builtins.readFile file);

  # Run one converter over a config file. `exe` is the package whose main
  # program reads the file; `args` precede the file argument.
  convert =
    {
      pkgs,
      name,
      exe,
      args ? [ ],
    }:
    file:
    let
      out = pkgs.runCommandLocal "stdlib-config-${name}" { nativeBuildInputs = [ exe ]; } ''
        mkdir -p "$out"
        if ${lib.getExe exe} ${lib.escapeShellArgs args} ${lib.escapeShellArg (toString file)} \
          > "$out/json" 2> "$out/error"; then
          rm -f "$out/error"
        else
          rm -f "$out/json"
        fi
      '';
    in
    if builtins.pathExists (out + "/error") then
      {
        ok = false;
        error = lib.removeSuffix "\n" (builtins.readFile (out + "/error"));
      }
    else
      {
        ok = true;
        value = json (out + "/json");
      };

  yaml =
    { pkgs }:
    convert {
      inherit pkgs;
      name = "yaml";
      exe = pkgs.yq-go;
      args = [ "-o=json" ];
    };
  hcl =
    { pkgs }:
    convert {
      inherit pkgs;
      name = "hcl";
      exe = pkgs.hcl2json;
    };

  # Extension -> format, or null when nothing matches.
  detect =
    file:
    let
      lower = lib.toLower (baseNameOf (toString file));
    in
    if lib.hasSuffix ".json" lower then
      "json"
    else if lib.hasSuffix ".toml" lower then
      "toml"
    else if lib.hasSuffix ".yaml" lower || lib.hasSuffix ".yml" lower then
      "yaml"
    else if
      lib.hasSuffix ".hcl" lower || lib.hasSuffix ".tf" lower || lib.hasSuffix ".tfvars" lower
    then
      "hcl"
    else
      null;
in
{
  inherit
    json
    toml
    yaml
    hcl
    convert
    detect
    ;
}
