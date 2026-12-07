# Composable CI preset: owns advisories.yml, a scheduled workflow that runs
# osv-scanner over the project's lockfiles.
# Attrpath: ci.github_actions.advisories.
#
# The scan needs the network and its result changes when an advisory is
# published, so it runs on a schedule and on demand, not on commit and not on
# pull requests. A found advisory fails the run.
#
# Does not write on enterShell; run `devenv tasks run ci:update-advisories`
# (or stdlib:update-generated). `scan-advisories` runs the same scan locally.
{ lib, tools, ... }:
let
  # Underscore prefix so devenv.load does not treat this as a preset leaf.
  inherit (import ./advisories/_workflow-text.nix { inherit lib; }) scanCommand workflowText;
in
{
  description = ''
    Own .github/workflows/advisories.yml, a scheduled osv-scanner run over the
    project's lockfiles, and the `scan-advisories` script that runs the same
    scan locally. Refresh the workflow with
    `devenv tasks run ci:update-advisories` (or stdlib:update-generated).
    Opt-in.
  '';
  when = _: true;
  defaultEnable = false;
  provides = [ "supply.advisories" ];
  tools = [ tools.scanners.osv-scanner ];

  module =
    { lib, ... }:
    {
      options.presets.ci.github_actions.advisories = {
        schedule = lib.mkOption {
          type = lib.types.str;
          default = "23 4 * * *";
          description = "When the scan runs, as a cron expression in UTC.";
        };
        excludes = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          example = [ ".agents/skills" ];
          description = ''
            Directories the scan skips, for vendored code the project does not
            maintain. Each entry is a directory, `g:<glob>` or `r:<regex>`, in
            the form osv-scanner's `--experimental-exclude` takes.
          '';
        };
      };
    };

  project =
    {
      config,
      lib,
      pkgs,
      options,
      stdlib,
      ...
    }:
    let
      cfg = config.presets.ci.github_actions.advisories;
      inherit (stdlib) generate;
      text = generate.ensureTrailingNewline (workflowText cfg);
      workflowFile = pkgs.writeText "advisories.yml" text;
      syncExec = generate.mkSyncFileExec {
        storePath = workflowFile;
        relPath = ".github/workflows/advisories.yml";
      };
    in
    lib.mkMerge [
      {
        stdlib.generated = [
          {
            path = ".github/workflows/advisories.yml";
            task = "ci:update-advisories";
            script = "sync-advisories-workflow";
            source = workflowFile;
          }
        ];

        scripts.sync-advisories-workflow.exec = syncExec;
        scripts.scan-advisories.exec = ''
          set -euo pipefail
          cd "$DEVENV_ROOT"
          ${scanCommand cfg}
        '';
      }
      # mkIf false still defines `tasks` and breaks fixtures without that option.
      (lib.optionalAttrs (options ? tasks) {
        tasks."ci:update-advisories".exec = syncExec;
      })
    ];
}
