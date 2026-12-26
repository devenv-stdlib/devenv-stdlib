# Render a MatrixPlan to GitHub Actions reusable-workflow YAML (test.yml shape).
# Optionally merges an AttachmentPlan into step slots around the primary command.
#
# YAML fragments (scalars, matrix rows, steps) live in
# ./private/github-actions-yaml.nix; this file assembles the job / workflow
# documents from them.
{ lib }:
let
  runners = import ../runners.nix { inherit lib; };
  matrixLib = import ../matrix.nix { inherit lib runners; };
  attachmentsLib = import ../attachments.nix { inherit lib; };
  yaml = import ../private/github-actions-yaml.nix { inherit lib; };

  inherit (yaml)
    ghaOs
    matrixRow
    padJob
    rowAttrs
    yamlScalar
    runYaml
    attachmentStepYaml
    slotStepsYaml
    renderAttachments
    ;
  jobYaml =
    plan: job:
    let
      cells = job.cells or [ ];
      jobOptional = job.optional or false;
      anyCellOptional = lib.any (c: c.optional or false) cells;
      # Only emit optional in include rows when mixed required/optional cells.
      keepOptional = !jobOptional && anyCellOptional;
      rows = map (cell: rowAttrs plan cell { inherit keepOptional; }) cells;
      strategy = matrixLib.defaultStrategy // (job.strategy or { });
      inherit (strategy) failFast maxParallel;
      testRun =
        job.command or (throw "ci.backends.github_actions: job '${job.name or "?"}' missing command");
      maxParallelYaml = if maxParallel == null then "" else "\n    max-parallel: ${toString maxParallel}";
      # Job-level continue-on-error only for job.optional; otherwise per-cell via matrix.
      # Interpolated snippets skip Nix '' dedent; match post-dedent sibling indent (padJob +2).
      continueYaml =
        if jobOptional then
          "\n  continue-on-error: true"
        else if anyCellOptional then
          "\n  continue-on-error: \${{ matrix.optional }}"
        else
          "";
      lint = plan.lintJob or null;
      isLint = lint != null && (job.name or null) == lint.name;
      needsYaml = if lint != null && !isLint then "\n  needs: ${lint.name}" else "";
      # Human-readable job titles (from #124); stay local to this renderer.
      displayName =
        if isLint then
          "Lint (prek)"
        else
          {
            python = "Python \${{ matrix.python_version }} (\${{ matrix.runner_name }})";
            rust = "Rust \${{ matrix.channel }} \${{ matrix.version }} (\${{ matrix.runner_name }})";
            go = "Go \${{ matrix.version }} (\${{ matrix.runner_name }})";
            javascript = "JavaScript \${{ matrix.runtime }} \${{ matrix.version }} (\${{ matrix.runner_name }})";
          }
          .${job.name} or "${job.name} (\${{ matrix.runner_name }})";
      attachmentPlan = plan.attachments or attachmentsLib.emptyPlan;
      slotted = attachmentsLib.bySlot attachmentPlan {
        provider = "github_actions";
        language = job.name or null;
      };
      preToolchain = slotStepsYaml slotted "pre-toolchain";
      preCommand = slotStepsYaml slotted "pre-command";
      postSlots = slotStepsYaml slotted "post-command";
      alwaysSlots = slotStepsYaml slotted "always";
      # Marker lines sit at step indent so empty-plan replace drops them with no
      # extra blank lines (byte-stable vs MatrixPlan phase-1 jobYaml).
      # pre-toolchain: after checkout/act, before nix/devenv toolchain bootstrap.
      # pre-command: after Install devenv (toolchain on PATH), before Test.
      body = ''
        ${job.name}:
          name: ${displayName}
          runs-on: ''${{ matrix.os }}${continueYaml}${needsYaml}
          strategy:
            fail-fast: ${if failFast then "true" else "false"}${maxParallelYaml}
            matrix:
              include:
        ${lib.concatMapStringsSep "\n" matrixRow rows}
          steps:
            - uses: actions/checkout@d23441a48e516b6c34aea4fa41551a30e30af803 # v6.1.0
            - name: Own workspace under act
              if: ''${{ env.ACT }}
              run: |
                sudo mkdir -p /home/runner/.cache/nix /nix
                # Volume-mounted /nix is root-owned; single-user install-nix needs runner.
                # Nested act matrix cells share one /nix volume; recursive chown races with
                # concurrent nix creating/removing .lock files (ENOENT → non-zero under bash -e).
                sudo chown -R "$(id -u):$(id -g)" "''${GITHUB_WORKSPACE}" /home/runner/.cache
                if ! sudo chown -R "$(id -u):$(id -g)" /nix; then
                  sudo chown "$(id -u):$(id -g)" /nix
                fi
            __ATTACH_PRE_TOOLCHAIN__
            - uses: cachix/install-nix-action@3dc140bfc76c49fbd4dd958429132e3746bcb086 # v31
            - name: Restore Nix store
              id: nix-cache
              if: ''${{ !env.ACT }}
              uses: nix-community/cache-nix-action/restore@7df957e333c1e5da7721f60227dbba6d06080569 # v7
              with:
                primary-key: nix-''${{ matrix.runner_name }}-''${{ github.job }}-''${{ hashFiles('devenv.lock', 'devenv.yaml') }}
                restore-prefixes-first-match: nix-''${{ matrix.runner_name }}-''${{ github.job }}-
            - uses: cachix/cachix-action@3ba601ff5bbb07c7220846facfa2cd81eeee15a1 # v16
              with:
                name: devenv
            - name: Install devenv
              run: |
                # Pin CLI to the locked modules rev (matches devenv.yaml require_version).
                rev="$(jq -r '.nodes.devenv.locked.rev' devenv.lock)"
                nix profile add "github:cachix/devenv/''${rev}"
            __ATTACH_PRE_COMMAND__
            - name: ${if isLint then "Lint" else "Test"}
              ${runYaml testRun}
            __ATTACH_POST__
            - name: Save Nix store
              if: ''${{ always() && !env.ACT && steps.nix-cache.outputs.hit-primary-key != 'true' }}
              uses: nix-community/cache-nix-action/save@7df957e333c1e5da7721f60227dbba6d06080569 # v7
              with:
                primary-key: ''${{ steps.nix-cache.outputs.primary-key }}
                gc-max-store-size-linux: 5G
            __ATTACH_ALWAYS__
      '';
    in
    # Body min-indent is 8 spaces (`        ${job.name}`), so markers dedent to
    # 4 spaces — same as post-dedent step list items.
    lib.replaceStrings
      [
        "    __ATTACH_PRE_TOOLCHAIN__\n"
        "    __ATTACH_PRE_COMMAND__\n"
        "    __ATTACH_POST__\n"
        "    __ATTACH_ALWAYS__\n"
      ]
      [
        preToolchain
        preCommand
        postSlots
        alwaysSlots
      ]
      body;

  emptyWorkflow =
    plan:
    let
      # One matrix value per profile, in the catalog's stable runner order
      # (matrix.runnerIds) — never a separate hard-coded label list.
      profileValues = lib.filter (v: v != null) (
        map (
          id:
          let
            bag = (plan.runnerProfiles.${id} or { }).providers.github_actions or { };
            runs = bag.runs-on or null;
          in
          if runs == null then
            null
          else if builtins.isList runs then
            if runs == [ ] then null else runs
          else
            [ runs ]
        ) (matrixLib.runnerIds plan.runnerProfiles)
      );
      # Unwrap single-label lists to scalars for the compact empty-matrix form.
      toMatrixValue = v: if builtins.isList v && lib.length v == 1 then lib.head v else v;
      raw =
        if profileValues == [ ] then
          throw "ci.backends.github_actions: empty workflow has no runner labels (runnerProfiles=${builtins.toJSON (lib.attrNames plan.runnerProfiles)})"
        else
          map toMatrixValue profileValues;
      scalars = lib.filter builtins.isString raw;
      lists = lib.filter builtins.isList raw;
      hasMulti = lists != [ ];
      emptyRows = lib.filter (r: r != null) (
        map (
          id:
          let
            bag = (plan.runnerProfiles.${id} or { }).providers.github_actions or { };
            runs = bag.runs-on or null;
          in
          if runs == null || runs == [ ] then
            null
          else
            rowAttrs ({ strict = false; } // plan) { runner = id; } { }
        ) (matrixLib.runnerIds plan.runnerProfiles)
      );
      matrixYaml =
        if hasMulti then
          "include:\n${
            lib.concatMapStringsSep "\n" matrixRow (
              lib.filter (r: builtins.isString r.os) emptyRows ++ lib.filter (r: builtins.isList r.os) emptyRows
            )
          }"
        else
          "os: [${lib.concatStringsSep ", " (map builtins.toJSON scalars)}]";
      emptyName = if hasMulti then "\${{ matrix.runner_name }}" else "\${{ matrix.os }}";
    in
    ''
      name: Test
      # TODO: cross-language version matrices (Rust × Python, …) are not supported.
      on:
        workflow_call:
      jobs:
        no-language-matrix:
          name: No language matrix (${emptyName})
          strategy:
            fail-fast: false
            matrix:
              ${matrixYaml}
          runs-on: ''${{ matrix.os }}
          steps:
            - run: echo "No languages enabled; skipping per-version devenv test."
    '';

  # Unpadded YAML for every job with cells: languages first, then other jobs by name.
  jobsYaml =
    plan:
    let
      jobs = plan.jobs or { };
      langOrder = [
        "python"
        "rust"
        "go"
        "javascript"
      ];
      ordered = lib.filter (n: (jobs.${n}.cells or [ ]) != [ ]) (
        lib.filter (n: jobs ? ${n}) langOrder
        ++ lib.filter (n: !(lib.elem n langOrder)) (lib.attrNames jobs)
      );

      lint = plan.lintJob or null;
      lintYaml =
        if lint == null || ordered == [ ] then
          ""
        else if jobs ? ${lint.name} then
          throw "ci.backends.github_actions: job name '${lint.name}' is reserved for the lint job"
        else
          let
            first = lib.head jobs.${lib.head ordered}.cells;
            cell = {
              optional = false;
            }
            // lib.optionalAttrs (first ? runner) { inherit (first) runner; }
            // lib.optionalAttrs (first ? os) { inherit (first) os; };
          in
          jobYaml plan {
            inherit (lint) name command;
            cells = [ cell ];
            strategy = {
              failFast = false;
            };
          };
    in
    lintYaml + lib.concatMapStrings (n: jobYaml plan jobs.${n}) ordered;

  # Render MatrixPlan → workflow YAML text.
  render =
    plan:
    let
      rawJobs = jobsYaml plan;
    in
    if rawJobs == "" then
      emptyWorkflow plan
    else
      ''
        name: Test
        # TODO: cross-language version matrices (Rust × Python, …) are not supported.
        # Each language is tested independently for its supported versions.
        on:
          workflow_call:
        # devenv test runs mise install; github: tools hit the GitHub API.
        env:
          MISE_GITHUB_TOKEN: ''${{ github.token }}
        jobs:
        ${padJob rawJobs}
      '';

in
{
  inherit
    matrixRow
    padJob
    jobYaml
    jobsYaml
    emptyWorkflow
    render
    ghaOs
    rowAttrs
    attachmentStepYaml
    renderAttachments
    yamlScalar
    ;
}
