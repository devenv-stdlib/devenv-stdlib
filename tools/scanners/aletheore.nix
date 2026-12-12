# Aletheore CLI (evidence-grounded scan / MCP). Catalog pin: pipx:aletheore.
# Local devenv leaf — enabled by presets.ci.github_actions.aletheore.
# Product / paid plans: https://www.aletheore.com
{ lib, stdlib, ... }:
let
  nonNix = stdlib.catalog;
  entry = nonNix.entryByName "aletheore";
  pin = if entry == null then "0.9.22" else entry.pin;
  miseKey = if entry == null then "pipx:aletheore" else entry.mise;
  bin = if entry == null then "aletheore" else nonNix.binName entry;
  installName = lib.replaceStrings [ ":" "/" ] [ "-" "-" ] miseKey;

  # Prefer the catalog-pinned install dir (not `latest` / version globs) so a
  # newer side install cannot shadow the pin. pipx/uv layouts put the CLI under
  # `<pin>/bin/<bin>`; a same-named `<pin>/<bin>` path is often a *directory*
  # (package tree) — require a regular file so `-x` alone cannot pick it.
  # `mise exec` with @pin is the fallback.
  #
  # pipx/uv wheels (numpy) dlopen libstdc++.so.6; Nix shells lack a host
  # libstdc++ on the dynamic linker path. Prefix LD_LIBRARY_PATH with
  # stdenv.cc.cc.lib (same libgcc/libstdc++ source as build-cleaner /
  # mr-boxington extraBuildInputs) before exec.
  package =
    pkgs:
    let
      libstdcxx = lib.makeLibraryPath [ pkgs.stdenv.cc.cc.lib ];
    in
    pkgs.writeShellScriptBin bin ''
      set -euo pipefail
      ${lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
        export LD_LIBRARY_PATH="${libstdcxx}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      ''}
      installs="''${XDG_DATA_HOME:-$HOME/.local/share}/mise/installs"
      for cand in \
        "$installs"/${lib.escapeShellArg installName}/${lib.escapeShellArg pin}/bin/${lib.escapeShellArg bin} \
        "$installs"/${lib.escapeShellArg installName}/${lib.escapeShellArg pin}/${lib.escapeShellArg bin}; do
        if [ -f "$cand" ] && [ -x "$cand" ]; then
          exec "$cand" "$@"
        fi
      done
      exec ${lib.getExe pkgs.mise} exec ${lib.escapeShellArg "${miseKey}@${pin}"} -- ${lib.escapeShellArg bin} "$@"
    '';
in
{
  name = "aletheore";
  category = "scanners";
  install = {
    kind = "catalog";
    name = "aletheore";
  };
  upgrade = "catalog";
  project =
    {
      pkgs,
      lib,
      options,
      ...
    }:
    lib.mkMerge (
      [
        {
          packages = [ (package pkgs) ];
        }
      ]
      ++ lib.optionals (options ? tasks) [
        {
          tasks."aletheore:install" = {
            exec = ''
              set -euo pipefail
              export PATH=${
                lib.escapeShellArg (
                  lib.makeBinPath [
                    pkgs.mise
                    pkgs.uv
                    pkgs.curl
                    pkgs.coreutils
                  ]
                )
              }:$PATH
              export MISE_PIPX_UVX=1
              # Install an explicit tool spec, ignoring the project config:
              # this leaf ships to consumers via lib.devenv.load, where the
              # dogfood-only mise:install task (modules/mise) may not exist and
              # mise.toml may be untrusted. Do not `mise trust` here -- trust is
              # persisted per project directory and would silently bypass
              # mise's consent gate for all future config content in every
              # consumer tree. MISE_NO_CONFIG avoids the "not trusted" error.
              # Pin from modules/non-nix/catalog.toml (pipx:aletheore).
              MISE_NO_CONFIG=1 mise install ${lib.escapeShellArg "${miseKey}@${pin}"}
            '';
            # devenv:files is a devenv built-in (always present): mise.toml is
            # written before this runs. Do not depend on mise:install -- that
            # task only exists in the dogfood tree and a dangling edge aborts
            # `devenv shell` / `devenv tasks run` in consumer trees.
            after = [ "devenv:files" ];
          };
          tasks."devenv:enterShell".after = [ "aletheore:install" ];
        }
      ]
    );
}
