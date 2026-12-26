# The scheduled advisories preset through the published loader: it owns
# advisories.yml and the scan that the workflow and a developer both run.
{ lib, stdlib, ... }:
let
  host = import <devenv4monorepo/tests/lib/devenv-host.nix> { inherit lib stdlib; };
  inherit
    (import <devenv4monorepo/presets/ci/github_actions/advisories/_workflow-text.nix> {
      inherit lib;
    })
    scanCommand
    workflowText
    ;

  # The project's own settings, as a list of modules.
  eval =
    project:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            writeText = name: text: {
              inherit name text;
              outPath = "/store/${name}";
            };
            osv-scanner = "osv-scanner-fixture";
          };
        }
        host
        (stdlib.devenv.load { })
      ]
      ++ project;
    }).config;

  on.presets.ci.github_actions.advisories.enable = true;
  workflowPath = ".github/workflows/advisories.yml";
  generatedOf = cfg: lib.findFirst (entry: entry.path == workflowPath) null cfg.stdlib.generated;

  defaults = {
    schedule = "23 4 * * *";
    excludes = [ ];
  };
in
{
  # Nothing turns the scan on for a project: not the catalog and not a
  # language.
  testAdvisoriesIsOffUntilEnabled = {
    expr =
      let
        cfg = eval [ { languages.python.enable = true; } ];
      in
      {
        preset = cfg.presets.ci.github_actions.advisories.enable;
        tool = cfg.tools.osv-scanner.enable;
        scanner = lib.elem "osv-scanner-fixture" cfg.packages;
        workflow = generatedOf cfg != null;
        scan = cfg.scripts ? scan-advisories;
        sync = cfg.scripts ? sync-advisories-workflow;
        task = cfg.tasks ? "ci:update-advisories";
      };
    expected = {
      preset = false;
      tool = false;
      scanner = false;
      workflow = false;
      scan = false;
      sync = false;
      task = false;
    };
  };

  # Turned on, the preset puts osv-scanner in the shell, tracks the workflow
  # as a generated file and adds the scan script. Entering the shell writes
  # nothing.
  testAdvisoriesOwnsTheWorkflowAndTheScan = {
    expr =
      let
        cfg = eval [ on ];
        generated = generatedOf cfg;
      in
      {
        applied = cfg.presets.ci.github_actions.advisories.result.applied;
        tool = cfg.tools.osv-scanner.enable;
        scanner = lib.elem "osv-scanner-fixture" cfg.packages;
        generated = {
          inherit (generated) path task script;
        };
        workflowIsTheDefaultText = generated.source.text == workflowText defaults + "\n";
        syncCopiesTheWorkflow = lib.hasInfix workflowPath cfg.scripts.sync-advisories-workflow.exec;
        scanRunsFromTheProjectRoot = lib.hasInfix ''cd "$DEVENV_ROOT"'' cfg.scripts.scan-advisories.exec;
        scanRunsTheCommand = lib.hasInfix (scanCommand defaults) cfg.scripts.scan-advisories.exec;
        updateTask = cfg.tasks ? "ci:update-advisories";
        compositeTask = cfg.tasks ? "stdlib:update-generated";
        shellEntryWrites = lib.hasInfix "sync-advisories-workflow" cfg.enterShell;
      };
    expected = {
      applied = true;
      tool = true;
      scanner = true;
      generated = {
        path = workflowPath;
        task = "ci:update-advisories";
        script = "sync-advisories-workflow";
      };
      workflowIsTheDefaultText = true;
      syncCopiesTheWorkflow = true;
      scanRunsFromTheProjectRoot = true;
      scanRunsTheCommand = true;
      updateTask = true;
      compositeTask = true;
      shellEntryWrites = false;
    };
  };

  # The project's schedule and excluded directories reach the workflow and
  # the scan.
  testAdvisoriesOptionsReachTheWorkflowAndTheScan = {
    expr =
      let
        settings = {
          schedule = "0 6 * * 1";
          excludes = [ ".agents/skills" ];
        };
        cfg = eval [
          on
          { presets.ci.github_actions.advisories = settings; }
        ];
      in
      {
        workflow = (generatedOf cfg).source.text == workflowText settings + "\n";
        scan = lib.hasInfix (scanCommand settings) cfg.scripts.scan-advisories.exec;
      };
    expected = {
      workflow = true;
      scan = true;
    };
  };

  # One recursive scan of the checkout. A project with no lockfile passes, and
  # an excluded path is quoted so the shell does not expand a glob.
  testAdvisoriesScanCommand = {
    expr = {
      default = scanCommand defaults;
      excluding = scanCommand {
        excludes = [
          ".agents/skills"
          "g:**/vendor"
        ];
      };
    };
    expected = {
      default = "osv-scanner scan source --recursive --allow-no-lockfiles .";
      excluding = "osv-scanner scan source --recursive --allow-no-lockfiles --experimental-exclude .agents/skills --experimental-exclude 'g:**/vendor' .";
    };
  };

  # The whole default workflow. It runs on a schedule and on demand, never on
  # a push or a pull request, and its token can only read the repository. The
  # token is also what lets mise fetch tools while the shell starts.
  testAdvisoriesWorkflowText = {
    expr = lib.splitString "\n" (workflowText defaults);
    expected = [
      "name: Dependency advisories"
      ""
      "permissions:"
      "  contents: read"
      ""
      "on:"
      "  schedule:"
      "    - cron: \"23 4 * * *\""
      "  workflow_dispatch:"
      ""
      "# devenv shell runs mise install; github: tools hit the GitHub API."
      "env:"
      "  MISE_GITHUB_TOKEN: \${{ github.token }}"
      ""
      "jobs:"
      "  advisories:"
      "    name: Dependency advisories (osv-scanner)"
      "    runs-on: ubuntu-24.04"
      "    steps:"
      "      - uses: actions/checkout@d23441a48e516b6c34aea4fa41551a30e30af803 # v6.1.0"
      "      - uses: cachix/install-nix-action@3dc140bfc76c49fbd4dd958429132e3746bcb086 # v31"
      "      - uses: cachix/cachix-action@3ba601ff5bbb07c7220846facfa2cd81eeee15a1 # v16"
      "        with:"
      "          name: devenv"
      "      - name: Install devenv"
      "        run: |"
      "          # Pin CLI to the locked modules rev (matches devenv.yaml require_version)."
      "          rev=\"$(jq -r '.nodes.devenv.locked.rev' devenv.lock)\""
      "          nix profile add \"github:cachix/devenv/\${rev}\""
      "      - name: Scan lockfiles for known advisories"
      "        run: devenv shell -- scan-advisories"
    ];
  };

  # The schedule is the only part of the workflow a project sets.
  testAdvisoriesWorkflowSchedule = {
    expr = lib.filter (lib.hasInfix "cron") (
      lib.splitString "\n" (workflowText (defaults // { schedule = "0 6 * * 1"; }))
    );
    expected = [ "    - cron: \"0 6 * * 1\"" ];
  };
}
