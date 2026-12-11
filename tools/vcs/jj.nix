# Jujutsu (jj) is a version-control CLI with automatic working-copy
# snapshots, first-class conflicts and an operation log. It runs on a Git
# backend (colocated repos are common). https://jj-vcs.github.io/jj
#
# jj refuses two neighbours, asserted here on the jj side so both a direct
# tools.<name>.enable and a preset enable fail the same way:
# - lane: a lane tree is a git worktree, and jj run inside it snapshots the
#   parent workspace instead of the lane's working copy. Use `jj workspace add`.
# - Entire: jj does not run git hooks, so Entire checkpoints cannot link.
#   Upstream: entireio/cli#3346 and jj-vcs/jj#3577.
#
# jj also snapshots every unignored file in the working copy, so artifacts
# written by the companion VCS tools would become part of `@`. When jj is
# enabled with sem, weave and/or inspect, the project payload appends their
# artifact names to .git/info/exclude - a local ignore file git and jj both
# read - so the tracked .gitignore stays untouched. This assumes a colocated
# workspace, the same rule sem and inspect follow under jj.
_:
let
  # Artifacts per writer. land.json is weave's `weave land --certificate`
  # output, written from either the weave or the sem stack.
  artifacts = {
    inspect = [ "inspect.json" ];
    sem = [ "view.html" ];
    weave = [ ];
  };
  shared = [ "land.json" ];
in
{
  name = "jj";
  category = "vcs";
  description = "Jujutsu VCS: automatic snapshots, first-class conflicts, operation log";
  install = {
    kind = "nix";
    attr = "jujutsu";
  };
  project =
    {
      config,
      lib,
      options,
      pkgs,
      ...
    }:
    let
      on = name: (config.tools.${name} or { }).enable or false;
      writers = lib.filter on (builtins.attrNames artifacts);
      entries = lib.sort (a: b: a < b) (
        lib.unique (shared ++ lib.concatMap (name: artifacts.${name}) writers)
      );
      # Idempotent append at shell entry: devenv `files` cannot append to a
      # file that already exists, and git creates .git/info/exclude at init.
      ignoreSnippet = ''
        _exclude="$DEVENV_ROOT/.git/info/exclude"
        if [ -d "$DEVENV_ROOT/.git" ]; then
          mkdir -p "$(dirname "$_exclude")"
          touch "$_exclude"
          for _entry in ${lib.concatStringsSep " " entries}; do
            grep -qxF "$_entry" "$_exclude" || printf '%s\n' "$_entry" >> "$_exclude"
          done
          unset _entry
        fi
        unset _exclude
      '';
    in
    lib.mkMerge [
      { packages = [ pkgs.jujutsu ]; }
      {
        assertions = [
          {
            assertion = !(config.tools.lane.enable or false);
            message = "lane and jj cannot share a working copy; use `jj workspace add` instead of lane under jj";
          }
          {
            assertion = !(config.tools.entire.enable or false);
            message = "Entire and jj are exclusive until upstream support (entireio/cli#3346, jj-vcs/jj#3577); use a Git spine or lane worktree for Entire";
          }
        ];
      }
      # Hosts without devenv's enterShell option (unit fixtures) skip the write.
      (lib.optionalAttrs (options ? enterShell) {
        enterShell = lib.mkIf (writers != [ ]) ignoreSnippet;
      })
    ];
}
