# Composable CI preset: owns language/OS test.yml matrix generation.
# Attrpath: ci.github_actions.language-matrix.
# Builds a MatrixPlan (stdlib.ci.matrix) and renders via the GHA backend.
{ lib, stdlib, ... }: {
  path = [
    "ci"
    "github_actions"
    "language-matrix"
  ];
  description = ''
    Generate .github/workflows/test.yml from stdlib.lang.*.ciMatrix flags and
    supported.* version policies via stdlib.ci.matrix (Ubuntu LTS runner profiles).
  '';
  # Always available; presets.ci.github_actions.language-matrix.enable can turn
  # the writer off.
  when = _: true;
  # Each cell of the generated test.yml runs enterTest. By default, git hooks
  # run once in a separate lint job.
  provides = [
    "ci.pipeline"
    "ci.tests"
  ];
  module =
    {
      config,
      lib,
      options,
      ...
    }:
    let
      cfg = config.presets.ci.github_actions.language-matrix;
    in
    {
      # Declare the version policies even when only the CI presets are loaded.
      imports = [
        ./_language-matrix-python.nix
      ]
      ++ map (file: (import file { inherit lib stdlib; }).module) [
        ../../python/supported.nix
        ../../rust/supported.nix
        ../../go/supported.nix
        ../../javascript/supported.nix
      ];
      options.presets.ci.github_actions.language-matrix =
        (import ./_language-matrix-dimensions.nix { inherit lib; })
        // {
          hooks = lib.mkOption {
            type = lib.types.enum [
              "separate"
              "external"
              "matrix"
            ];
            default = "separate";
            description = ''
              Where generated CI runs git hooks. "separate" generates one lint job
              before the matrix cells, "external" relies on a lint job in the caller,
              and "matrix" runs the hooks in every matrix cell.
            '';
          };
          runTestHooks = lib.mkOption {
            type = lib.types.bool;
            default = true;
            internal = true;
            description = "Run git hooks during devenv test. Generated matrix cells set this to false.";
          };
        };
      config = lib.optionalAttrs (options ? tasks) {
        tasks = lib.mkIf (!cfg.runTestHooks && ((config.git-hooks or { }).enable or false)) {
          "devenv:git-hooks:run".exec = lib.mkForce ''echo "Git hooks run in the lint job."'';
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
      versions = stdlib.versions { catalog = stdlib.toolchainCatalog; };
      inherit (stdlib) log ci generate;

      # CI matrix inputs (supported.* and per-language ciMatrix) come from
      # presets/<lang>/supported.nix and related tool presets. When a language's
      # preset is not loaded, use languages.<lang>.enable unless the project
      # explicitly sets that language's ciMatrix flag.
      langOn = name: (config.languages.${name} or { }).enable or false;
      usePresets = config ? stdlib.lang;
      flag = name: (config.stdlib.lang.${name} or { }).ciMatrix or false;
      selected =
        name:
        let
          preset =
            if name == "typescript" then
              [
                "presets"
                "typescript"
                "ci-matrix"
                "enable"
              ]
            else
              [
                "presets"
                name
                "supported"
                "enable"
              ];
        in
        if !usePresets then
          langOn name
        else if lib.hasAttrByPath preset options then
          flag name
        else if lib.hasAttr name (config.stdlib.lang or { }) then
          flag name
        else
          langOn name;
      pythonOn = selected "python";
      rustOn = selected "rust";
      goOn = selected "go";
      javascriptOn = selected "javascript" || selected "typescript";

      snapshot =
        log.debug' "ci.github_actions.language-matrix snapshot"
          {
            inherit
              pythonOn
              rustOn
              goOn
              javascriptOn
              ;
          }
          {
            inherit
              pythonOn
              rustOn
              goOn
              javascriptOn
              ;
            inherit (config.supported)
              python
              rust
              go
              javascript
              ;
          };

      problemList = versions.problems snapshot;

      # MatrixPlan → GHA YAML (no workflowText shim). The plan is checked
      # first (stdlib.assert.ci): every job has cells and effective steps, and
      # every cell runner is a runner catalog entry that satisfies the job's
      # OS / CPU / memory floors. checkPlan returns the plan, so rendering it
      # forces the asserts.
      matrixArgs = snapshot // {
        inherit (config.presets.ci.github_actions.language-matrix)
          hooks
          arches
          fixtures
          runnerProfiles
          fixtureProfiles
          expansionProfile
          ;
        strategy =
          let
            st = config.presets.ci.github_actions.language-matrix.strategy;
          in
          {
            inherit (st)
              failFast
              maxParallel
              maxCells
              ;
          };
      };
      matrixPlan = versions.languageMatrixPlan matrixArgs;
      checkedPlan = stdlib."assert".ci.checkPlan { plan = matrixPlan; };
      workflowYaml = ci.backends.github_actions.render checkedPlan;

      workflowFile = lib.throwIf (problemList != [ ]) (lib.concatStringsSep "\n" problemList) (
        pkgs.writeText "test.yml" (generate.ensureTrailingNewline workflowYaml)
      );
      syncExec = generate.mkSyncFileExec {
        storePath = workflowFile;
        relPath = ".github/workflows/test.yml";
      };

      # actionlint does not know newer GitHub-hosted runner labels yet (see
      # actionlint's self-hosted-runner.labels config). Generate the allow-list
      # from the same runner profiles that render test.yml so the workflow the
      # stdlib writes passes the stdlib actionlint linter out of the box.
      runnerLabels = lib.sort (a: b: a < b) ((ci.matrix.report matrixPlan).runners or [ ]);
      actionlintYaml = lib.concatStringsSep "\n" (
        [
          "# Generated by devenv-stdlib (ci.github_actions.language-matrix)."
          "# actionlint does not list newer GitHub-hosted runner labels yet."
          "self-hosted-runner:"
          "  labels:"
        ]
        ++ map (label: "    - ${label}") runnerLabels
      );
      actionlintFile = pkgs.writeText "actionlint.yaml" (generate.ensureTrailingNewline actionlintYaml);
      syncActionlintExec = generate.mkSyncFileExec {
        storePath = actionlintFile;
        relPath = ".github/actionlint.yaml";
      };
    in
    lib.mkMerge [
      {
        stdlib = {
          # Structured matrix for stdlib.report (devenv evaluator).
          markers.ciMatrix = versions.languageMatrixReport matrixArgs;
          # Full MatrixPlan (expanded cells) for tooling / future backends.
          markers.ciMatrixPlan = matrixPlan;

          generated = [
            {
              path = ".github/workflows/test.yml";
              task = "ci:update-language-matrix";
              script = "sync-language-versions-workflow";
              source = workflowFile;
            }
            {
              path = ".github/actionlint.yaml";
              task = "ci:update-actionlint";
              script = "sync-language-versions-actionlint";
              source = actionlintFile;
            }
          ];
        };

        scripts.sync-language-versions-workflow.exec = syncExec;
        scripts.sync-language-versions-actionlint.exec = syncActionlintExec;
      }
      # mkIf false still defines `tasks` and breaks fixtures without that option.
      (lib.optionalAttrs (options ? tasks) {
        tasks."ci:update-language-matrix".exec = syncExec;
        tasks."ci:update-actionlint".exec = syncActionlintExec;
        tasks."ci:language-matrix-lint" = {
          description = "Run git hooks once for the language-matrix CI workflow.";
          after = [
            "devenv:enterShell"
          ]
          ++ lib.optional ((config.git-hooks or { }).enable or false) "devenv:git-hooks:run";
          exec = ''echo "Language-matrix lint completed."'';
        };
      })
    ];
}
