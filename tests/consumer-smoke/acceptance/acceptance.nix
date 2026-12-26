# Consumer acceptance examples from the PRDs. Loaded into the scratch consumer
# after the canonical starter consumer has passed.
{
  inputs,
  config,
  lib,
  pkgs,
  stdlib,
  ...
}:
let
  versions = stdlib.versions { catalog = stdlib.toolchainCatalog; };
  plan = versions.languageMatrixPlan {
    pythonOn = true;
    python = versions.emptyPython // {
      min = "3.12";
    };
  };
  check = id: assertion: {
    inherit assertion;
    message = "Consumer acceptance check failed: ${id}";
  };
in
{
  options.acme = {
    token = lib.mkOption {
      type = lib.types.str;
      default = "present";
    };
    lab = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
  };

  config = {
    # #213: obligations and policy.
    presets.acme.baseline.enable = true;
    stdlib.policy.strict = true;
    stdlib.policy.docs.link-check.waiver = "no published docs yet";
    stdlib.policy.python.mode = "strict";

    # #203 / #213: skills mandate.
    stdlib.skills = {
      require = [
        "writing-plans"
        "create-prd"
      ];
      requirePacks = [ "agent-skills" ];
    };

    # #203: configuration and execution assertions.
    stdlib."assert".config = [
      {
        path = "config.toml";
        format = "toml";
        expect."server.port" = 8080;
      }
      {
        path = "nginx.conf";
        format = "augeas";
        lens = "Nginx.lns";
        expect."http.server.listen" = "80";
      }
    ];
    stdlib."assert".exec = {
      enable = true;
      commands = [
        {
          name = "jq-version";
          argv = [
            "jq"
            "--version"
          ];
          packages = [ pkgs.jq ];
        }
      ];
    };

    # #215: categories.
    tools.acme-lab.enable = true;
    stdlib.categories.policies.python.mode = "auto";
    stdlib.categories.warnings = {
      enable = true;
      strict = false;
      unrelatedParticipation.enable = true;
    };
    stdlib.categories.policies.python.unrelatedParticipation.warn = false;
    stdlib.categories.categoryRegistry = {
      autofill = true;
      requireCensus = true;
    };

    # #216: version gates.
    tools.acme-ruff.enable = true;

    # #217: tasks.
    presets.acme.workflow.enable = true;
    tasks."acme:build".exec = ''echo build >> "$DEVENV_ROOT/.devenv-workflow"'';

    # #218: preset requirements.
    presets.python.lint.ruff.enable = true;

    # #220: test harness.
    stdlib.nixUnit.nixPathRootName = "mono";

    # #221: language options.
    supported.python.max = "3.13";
    typescript.bundler = "vite";
    pythonTypeChecker = "pyright";

    # #222 and #223: generated files and CI.
    presets.ci.github_actions.language-matrix.enable = true;
    stdlib.gitignore.enable = true;

    # #224: report and status.
    stdlib.report.enable = true;
    stdlib.report.enterShell = true;

    assertions = [
      (check "#213 custom bundle" config.presets.acme.baseline.result.applied)
      (check "#213 custom obligation" (config.stdlib.policy.acme.license.waiver == null))
      (check "#215 category resolution" (
        builtins.isAttrs (inputs.devenv-stdlib.lib.categories.resolve "lang.python.linters")
      ))
      (check "#215 language availability" (stdlib.categories.policy.languageAvailable "python" config))
      (check "#215 overlay tool" config.tools.acme-lab.enable)
      (check "#216 version gate" (
        stdlib.tool.version.satisfies {
          installed = "0.6.0";
          min = "0.6.0";
        }
        && !(stdlib.tool.version.satisfies {
          installed = "0.5.7";
          min = "0.6.0";
        })
      ))
      (check "#217 workflow before" (builtins.elem "acme:build" config.tasks."acme-ruff:before".before))
      (check "#217 workflow after" (builtins.elem "acme:build" config.tasks."acme-ruff:after".after))
      (check "#218 included preset" config.presets.python.lint.ruff.result.applied)
      (check "#218 preset tool" config.tools.pyright.enable)
      (check "#220 test root" (config.stdlib.nixUnit.nixPathRootName == "mono"))
      (check "#221 language" (config.languages.python.enable && !config.languages.rust.enable))
      (check "#222 generated files" (
        builtins.any (f: f.path == ".github/workflows/test.yml") config.stdlib.generated
      ))
      (check "#223 runners" (stdlib.ci.runners.select { arch = "aarch64"; } != [ ]))
      (check "#223 matrix" (builtins.isAttrs (stdlib.ci.matrix.report plan)))
      (check "#224 report" (config.stdlib.report.enable && config.stdlib.report.enterShell))
    ];

    env.ACME_ACCEPTANCE = "enabled";
  };
}
