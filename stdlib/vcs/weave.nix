# Git merge-driver wiring for weave (Ataraxy Labs).
#
# weave setup writes merge.weave.* into the repo git config and merge=weave
# attribute rules (.gitattributes or .git/info/attributes with --local).
# jj ignores .gitattributes for merges; use presets.vcs.jj-weave there.
#
# The shell hook is a no-op when weave or weave-driver is missing from PATH
# (prints a single notice). Nothing auto-enables (decision 12).
{ lib }:
let
  enterShellBody =
    cfg:
    lib.concatStringsSep "\n" (
      lib.filter (line: line != "") [
        "# stdlib.vcs.weave: configure the git merge driver at shell entry."
        ''if [ -e "''${DEVENV_ROOT}/.git" ]; then''
        (lib.optionalString (cfg.driver != null) "_weave_driver=${lib.escapeShellArg cfg.driver}")
        (lib.optionalString (cfg.driver == null) "_weave_driver=weave-driver")
        ''if command -v weave >/dev/null 2>&1 && command -v "''${_weave_driver}" >/dev/null 2>&1; then''
        "_args=(setup)"
        (lib.optionalString cfg.local "_args+=(--local)")
        (lib.optionalString (cfg.driver != null) ''_args+=(--driver "''${_weave_driver}")'')
        ''if weave "''${_args[@]}"; then''
        ''echo "stdlib.vcs.weave: git merge driver configured" >&2''
        "else"
        ''echo "stdlib.vcs.weave: weave setup failed; git merge driver not configured" >&2''
        "fi"
        "else"
        ''echo "stdlib.vcs.weave: weave and weave-driver must be on PATH; git merge driver not configured" >&2''
        "fi"
        "unset _args _weave_driver"
        "fi"
      ]
    );
in
{
  optionsModule =
    { lib, ... }:
    {
      options.stdlib.vcs.weave = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            At each `devenv shell` entry, run `weave setup` in a git checkout
            when weave and weave-driver are on PATH. Writes merge.weave.* and
            merge=weave attribute rules (.gitattributes, or
            .git/info/attributes when local = true). Inert with a notice when
            the binaries are missing. Does not replace presets.vcs.jj-weave
            for jj-driven merges.
          '';
        };
        local = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Pass --local to weave setup so attribute rules go to
            .git/info/attributes instead of .gitattributes.
          '';
        };
        driver = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = ''
            Optional path to weave-driver for weave setup --driver. When null,
            weave-driver must be on PATH (git invokes it by name).
          '';
        };
      };
    };

  module =
    {
      config,
      lib,
      options,
      ...
    }:
    let
      cfg = config.stdlib.vcs.weave;
      body = enterShellBody cfg;
    in
    {
      config = lib.mkMerge [
        (lib.optionalAttrs (options ? enterShell) {
          enterShell = lib.mkIf cfg.enable body;
        })
      ];
    };
}
