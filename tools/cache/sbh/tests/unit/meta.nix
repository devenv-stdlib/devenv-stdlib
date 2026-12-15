{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/cache/sbh.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  sbh = byName."sbh".spec;

  resolve =
    raw:
    if builtins.isFunction raw then
      raw {
        pkgs = { };
        config = { };
      }
    else
      raw;

  taskLeaves = lib.sort (a: b: a < b) (builtins.attrNames (resolve (sbh.tasks or { })));

  # No `processes` in the args, so the daemon block stays off and this is the
  # shell-only half of `project`.
  projectWithoutProcesses = resolve' {
    pkgs = {
      sbh = "sbh-fixture";
    };
    config = { };
    options = { };
  };
  resolve' = args: if builtins.isFunction sbh.project then sbh.project args else sbh.project;
in
{
  testStdlibSbhIsBinary = {
    expr = {
      inherit (sbh)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (sbh.install) kind;
      packageIsFn = builtins.isFunction sbh.install.package;
      inherit taskLeaves;
      # The custom `project` replaces the install.kind = binary default, so it
      # has to put the package on PATH itself.
      addsPackage = projectWithoutProcesses.packages == [ "sbh-fixture" ];
      # Guarded by `options ? processes`: fixture hosts without devenv's
      # processes module must not get the attr.
      hasProcesses = projectWithoutProcesses ? processes;
      declaresOptions = lib.sort (a: b: a < b) (builtins.attrNames sbh.options.tools.sbh);
    };
    expected = {
      category = "cache";
      upgrade = "self";
      defaultEnable = false;
      kind = "binary";
      packageIsFn = true;
      path = [
        "cache"
        "sbh"
      ];
      taskLeaves = [
        "doctor"
        "status"
      ];
      addsPackage = true;
      hasProcesses = false;
      declaresOptions = [
        "ballastFileCount"
        "ballastFileSizeMiB"
        "daemon"
        "reclaim"
        "targetIdleHours"
      ];
    };
  };

  # The generated config is what keeps a dev shell out of ~/.config/sbh and
  # off the stock 10 GiB ballast pool.
  testStdlibSbhConfigIsRepoLocal = {
    expr =
      let
        shell = projectWithoutProcesses.enterShell;
        has = needle: lib.hasInfix needle shell;
      in
      {
        stateBallast = has ''ballast_dir = "$DEVENV_STATE/sbh/ballast"'';
        pinnedCount = has "file_count = 4";
        pinnedSize = has "file_size_bytes = 268435456";
        exportsConfig = has ''export SBH_CONFIG="$DEVENV_STATE/sbh/config.toml"'';
        touchesHome = has ".config/sbh";
      };
    expected = {
      stateBallast = true;
      pinnedCount = true;
      pinnedSize = true;
      exportsConfig = true;
      touchesHome = false;
    };
  };

  # The whole point of the leaf: clear cargo artifacts and nothing else. An
  # empty root_paths keeps the stock /tmp, /var/tmp and /data/tmp sweep off;
  # the repository rides in as a target-only root instead.
  testStdlibSbhScannerTargetsCargoArtifacts = {
    expr =
      let
        shell = projectWithoutProcesses.enterShell;
        has = needle: lib.hasInfix needle shell;
      in
      {
        noRootPaths = has "root_paths = []";
        targetOnlyRoot = has ''target_only_roots = ["$DEVENV_ROOT"]'';
        idleHours = has "target_only_idle_hours = 24";
        reclaimsByDefault = has "dry_run = false";
      };
    expected = {
      noRootPaths = true;
      targetOnlyRoot = true;
      idleHours = true;
      reclaimsByDefault = true;
    };
  };

  testStdlibSbhReclaimOptOutSetsDryRun = {
    expr =
      let
        shell =
          (resolve' {
            pkgs = {
              sbh = "sbh-fixture";
            };
            config.tools.sbh = {
              daemon = true;
              ballastFileCount = 2;
              ballastFileSizeMiB = 512;
              reclaim = false;
              targetIdleHours = 2;
            };
            options = { };
          }).enterShell;
      in
      {
        dryRun = lib.hasInfix "dry_run = true" shell;
        idleHours = lib.hasInfix "target_only_idle_hours = 2" shell;
        count = lib.hasInfix "file_count = 2" shell;
        size = lib.hasInfix "file_size_bytes = 536870912" shell;
      };
    expected = {
      dryRun = true;
      idleHours = true;
      count = true;
      size = true;
    };
  };
}
