# Local rustfmt via treefmt, edition-aware. Shares lang.rust.linters.formatter
# with apfmt, so the two are mutually exclusive.
{
  name = "rustfmt";
  category = "lang.rust.linters.formatter";
  install.kind = "project";
  provides = [ "rust.format" ];
  project =
    {
      config,
      lib,
      options,
      pkgs,
      ...
    }:
    let
      edition = config.supported.rust.edition or null;
      rustCfg = config.languages.rust or { };
      # A toolchain file sets only toolchainPackage (devenv v2.4.0 rust.nix:486-496,
      # src/modules/languages/rust.nix),
      # so the profile may or may not contain rustfmt. Decide at run time.
      hasToolchainPackage = options.languages.rust.toolchainPackage.isDefined or false;
      rustfmtPackage =
        if (rustCfg.toolchainFile or null) != null && hasToolchainPackage then
          pkgs.writeShellScriptBin "rustfmt" ''
            if [ -x "${rustCfg.toolchainPackage}/bin/rustfmt" ]; then
              exec "${rustCfg.toolchainPackage}/bin/rustfmt" "$@"
            else
              exec "${pkgs.rustfmt}/bin/rustfmt" "$@"
            fi
          ''
        else
          (rustCfg.toolchain or { }).rustfmt or null;
    in
    {
      # Format via devenv treefmt (not a separate git-hooks.rustfmt entry).
      # treefmt passes matched paths to the formatter; use rustfmt directly
      # (cargo fmt is crate-oriented and unsupported for treefmt file lists).
      # treefmt-nix defaults programs.rustfmt.edition to "2024". When
      # supported.rust.edition is set, pass it. When unset, omit --edition
      # so rustfmt.toml can supply it (bare rustfmt otherwise defaults to
      # 2015). Always keep skip_children so out-of-line modules are not
      # double-formatted. Prefer setting supported.rust.edition (the Copier
      # template does) for an explicit workspace edition.
      # The treefmt rustfmt must be the selected toolchain's rustfmt, not
      # nixpkgs'. languages.rust.toolchain.rustfmt defaults to pkgs.rustfmt, so
      # a toolchain without the component still falls back. mkOverride 1250
      # keeps any consumer definition (plain or mkDefault) winning.
      treefmt.config = lib.mkMerge [
        (
          if edition != null then
            {
              programs.rustfmt = {
                enable = true;
                inherit edition;
              };
            }
          else
            {
              programs.rustfmt.enable = true;
              settings.formatter.rustfmt.options = lib.mkForce [
                "--config"
                "skip_children=true"
              ];
            }
        )
        (lib.optionalAttrs (rustfmtPackage != null) {
          # 1250: weaker than any definition (plain 100, mkDefault 1000), still
          # stronger than the treefmt-nix option default (1500).
          programs.rustfmt.package = lib.mkOverride 1250 rustfmtPackage;
        })
      ];
    };
}
