# when inherits rust category policy (languages.rust.enable or override).
{ lib, stdlib, ... }:
let
  versions = stdlib.versions { };
  versionPolicy = import ../_shared/_version-policy.nix { inherit lib; };
  uniqueListOf = import ../_shared/unique-list.nix { inherit lib; };
in
{
  path = [
    "rust"
    "supported"
  ];
  description = "supported.rust options and CI matrix flag when Rust is available.";
  module = _: {
    # The CI matrix preset imports this module too; load it only once.
    key = "devenv-stdlib/supported/rust";
    options.supported.rust = lib.mkOption {
      type = lib.types.submodule {
        options = versionPolicy {
          channels = lib.mkOption {
            type = uniqueListOf (lib.types.enum versions.rustChannels);
            default = [ "stable" ];
            description = "Rust channels. stable is required; beta and nightly are optional extras. Repeated entries are kept once, in first-seen order.";
          };
          compilers = lib.mkOption {
            type = uniqueListOf (lib.types.enum versions.rustCompilers);
            default = [ "cargo" ];
            description = ''
              Rust build frontends. cargo (rustc) is the default; forge adds
              the Forge codegen backend's cargo wrapper beside it, so both can
              be selected. At least one is required. Repeated entries are kept
              once, in first-seen order.
            '';
          };
          edition = lib.mkOption {
            type = lib.types.nullOr (lib.types.enum versions.rustEditions);
            default = null;
            description = ''
              Optional workspace Rust edition for rustfmt.
              Cargo.toml crates should use the same edition. Recommended defaults
              to 2024, which needs rustc 1.85+.
            '';
          };
        };
      };
      default = { };
    };
  };
  project.stdlib.lang.rust.ciMatrix = true;
}
