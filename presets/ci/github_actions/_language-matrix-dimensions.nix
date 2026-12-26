# Options of presets.ci.github_actions.language-matrix that select matrix
# dimensions and execution strategy. Names match versions.languageMatrixPlan.
{ lib }:
let
  uniqueListOf = import ../../_shared/unique-list.nix { inherit lib; };
  positive = lib.types.nullOr lib.types.ints.positive;
in
{
  arches = lib.mkOption {
    type = uniqueListOf (
      lib.types.enum [
        "x86_64"
        "aarch64"
      ]
    );
    default = [ "x86_64" ];
    example = [
      "x86_64"
      "aarch64"
    ];
    description = "Architectures whose runner profiles participate in the CI matrix.";
  };

  fixtures = lib.mkOption {
    type = uniqueListOf lib.types.str;
    default = [ ];
    example = [
      "none"
      "postgres"
    ];
    description = ''
      Fixture values for the CI matrix. Each cell enables the services of its
      fixture on the devenv test command. An empty list omits the fixture dimension.
    '';
  };

  runnerProfiles = lib.mkOption {
    type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
    default = null;
    description = ''
      Runner profiles keyed by runner catalog id, for example
      stdlib.ci.runners.profilesFor [ "ubuntu-2604-x86_64" ]. Filtered by arches.
      null uses the built-in Ubuntu LTS runner profiles.
    '';
  };

  fixtureProfiles = lib.mkOption {
    type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
    default = null;
    description = ''
      Fixture catalog keyed by fixture name. Each entry has a services attrset
      of devenv service options. Replaces the built-in catalog when set;
      null uses stdlib.ci.matrix.defaultFixtureProfiles.
    '';
  };

  expansionProfile = lib.mkOption {
    type = lib.types.nullOr (
      lib.types.enum [
        "pr"
        "schedule"
        "push"
      ]
    );
    default = null;
    description = ''
      Expansion profile applied to the CI matrix. "pr" keeps current-LTS runners;
      "schedule" and "push" keep every cell. null keeps the full matrix.
    '';
  };

  strategy = lib.mkOption {
    type = lib.types.submodule {
      options = {
        failFast = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Cancel remaining matrix cells when one cell fails.";
        };
        maxParallel = lib.mkOption {
          type = positive;
          default = null;
          description = "Maximum number of matrix cells to run in parallel. null uses the provider default.";
        };
        maxCells = lib.mkOption {
          type = positive;
          default = null;
          description = "Maximum number of cells allowed in each language job. null disables the limit.";
        };
      };
    };
    default = { };
    description = "Execution strategy for generated CI matrix jobs.";
  };
}
