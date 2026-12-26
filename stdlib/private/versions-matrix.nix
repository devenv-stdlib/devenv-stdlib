# CI matrix plan for the language matrix: the MatrixPlan built from the
# supported/on flags, the legacy report rows, and the YAML fragments. Sits on
# stdlib.ci (MatrixPlan IR + GHA backend) and versions-policy.nix.
{
  lib,
  catalog ? { },
}:
let
  policy = import ./versions-policy.nix { inherit lib catalog; };
  inherit (policy)
    emptyPolicy
    boundProblems
    cycleLabel
    resolvedVersionsFor
    ;

  # MatrixPlan IR + GHA backend (stdlib.ci).
  ci = import ../ci { inherit lib; };
  inherit (ci) matrix;
  gha = ci.backends.github_actions;
  jsRuntimes = [
    "nodejs"
    "bun"
    "deno"
  ];

  pythonImpls = [
    "cpython"
    "pypy"
  ];

  rustChannels = [
    "stable"
    "beta"
    "nightly"
  ];

  # Rust build frontends. cargo (rustc) is the default; forge is the Forge
  # codegen backend's cargo wrapper and can be selected beside it.
  rustCompilers = [
    "cargo"
    "forge"
  ];

  rustEditions = [
    "2015"
    "2018"
    "2021"
    "2024"
  ];

  rustEditionSince = {
    "2015" = "1.0.0";
    "2018" = "1.31.0";
    "2021" = "1.56.0";
    "2024" = "1.85.0";
  };

  rustfmtEditionArgs =
    edition:
    lib.optionals (edition != null) [
      "--edition"
      edition
    ];

  rustEditionTooOld =
    edition: version:
    edition != null
    && version != null
    && lib.hasAttr edition rustEditionSince
    && lib.versionOlder version rustEditionSince.${edition};

  rustEditionBoundProblem =
    label: edition: version:
    lib.optional (rustEditionTooOld edition version) "supported.rust.edition ${edition} requires rustc ${rustEditionSince.${edition}} or newer (${label} is ${version})";

  # Host policy: the current Ubuntu LTS and the previous one. The default
  # MatrixPlan runner profiles are the single policy list; releases and labels
  # are read from their catalog entries (stdlib/ci/runners.nix).
  ubuntuLtsProfiles = lib.sort (a: b: lib.versionOlder a.release b.release) (
    lib.attrValues matrix.defaultRunnerProfiles
  );

  # A runner profile's GHA labels as one report string (comma-joined if multi).
  profileOsLabel =
    p:
    let
      runs = (p.providers or { }).github_actions.runs-on or [ ];
      labels = if builtins.isList runs then runs else [ runs ];
    in
    if lib.length labels == 1 then lib.head labels else lib.concatStringsSep "," labels;

  ubuntuLts = {
    previous = (lib.head ubuntuLtsProfiles).release;
    current = (lib.last ubuntuLtsProfiles).release;
  };

  ubuntuRunners = map profileOsLabel ubuntuLtsProfiles;

  crossOs = rows: lib.concatMap (os: map (row: { inherit os; } // row) rows) ubuntuRunners;

  emptyPython = emptyPolicy // {
    implementations = [ "cpython" ];
  };

  emptyRust = emptyPolicy // {
    channels = [ "stable" ];
    compilers = [ "cargo" ];
    edition = null;
  };

  emptyGo = emptyPolicy;

  emptyJavascript = {
    runtimes = [ ];
    nodejs = emptyPolicy;
    bun = emptyPolicy;
    deno = emptyPolicy;
  };

  problems =
    {
      pythonOn ? false,
      rustOn ? false,
      goOn ? false,
      javascriptOn ? false,
      python ? emptyPython,
      rust ? emptyRust,
      go ? emptyGo,
      javascript ? emptyJavascript,
    }:
    lib.flatten [
      (lib.optional (
        pythonOn && python.min == null
      ) "languages.python.enable requires supported.python.min")
      (lib.optional (
        pythonOn && python.min != null && lib.versionOlder python.min "3"
      ) "supported.python.min must be Python 3 or above (got ${python.min})")
      (lib.optional (
        pythonOn && python.max != null && lib.versionOlder python.max "3"
      ) "supported.python.max must be Python 3 or above (got ${python.max})")
      (lib.optional (
        pythonOn && python.max != null && python.min != null && lib.versionOlder python.max python.min
      ) "supported.python.max (${python.max}) is older than min (${python.min})")
      (lib.optional (
        pythonOn && python.implementations == [ ]
      ) "supported.python.implementations must include cpython and/or pypy")
      (lib.optionals pythonOn (boundProblems "python" "supported.python" python))

      (lib.optional (rustOn && rust.min == null) "languages.rust.enable requires supported.rust.min")
      (lib.optional (
        rustOn && rust.max != null && rust.min != null && lib.versionOlder rust.max rust.min
      ) "supported.rust.max (${rust.max}) is older than min (${rust.min})")
      (lib.optionals rustOn (
        rustEditionBoundProblem "min" rust.edition rust.min
        ++ rustEditionBoundProblem "max" rust.edition rust.max
      ))
      (lib.optional (
        rustOn && !(lib.elem "stable" rust.channels)
      ) "supported.rust.channels must include stable")
      (lib.optional (
        rustOn && (rust.compilers or emptyRust.compilers) == [ ]
      ) "supported.rust.compilers must include cargo and/or forge")
      (lib.optionals rustOn (boundProblems "rust" "supported.rust" rust))

      (lib.optional (goOn && go.min == null) "languages.go.enable requires supported.go.min")
      (lib.optional (
        goOn && go.max != null && go.min != null && lib.versionOlder go.max go.min
      ) "supported.go.max (${go.max}) is older than min (${go.min})")
      (lib.optionals goOn (boundProblems "go" "supported.go" go))

      (lib.optional (javascriptOn && javascript.runtimes == [ ])
        "languages.javascript or languages.typescript requires supported.javascript.runtimes (nodejs, bun, deno)"
      )
      (lib.concatMap (
        runtime:
        let
          pol = javascript.${runtime};
          label = "supported.javascript.${runtime}";
        in
        lib.optionals (javascriptOn && lib.elem runtime javascript.runtimes) (
          [
            (lib.optional (pol.min == null) "${label}.min is required when ${runtime} is selected")
            (lib.optional (
              pol.max != null && pol.min != null && lib.versionOlder pol.max pol.min
            ) "${label}.max (${pol.max}) is older than min (${pol.min})")
          ]
          ++ boundProblems runtime label pol
        )
      ) jsRuntimes)
    ];

  # Compat shims — prefer stdlib.ci.backends.github_actions.*.
  inherit (gha) matrixRow padJob;
  jobYaml =
    name: rows: testRun:
    let
      # Legacy entry: language rows × ubuntu runners as raw `os` cells (no profiles).
      cells = map (row: row // { optional = false; }) (crossOs rows);
      plan = {
        runnerProfiles = { };
        strict = false;
        jobs.${name} = {
          inherit name cells;
          command = testRun;
          strategy = {
            failFast = false;
          };
        };
      };
    in
    gha.jobYaml plan plan.jobs.${name};

  nodePackage = version: "nodejs_${lib.versions.major version}";

  # Default runner profile ids (ubuntu LTS previous + current, x86_64).
  defaultRunnerIds = lib.attrNames matrix.defaultRunnerProfiles;

  # Build a MatrixPlan from the language-matrix snapshot (supported.* + flags).
  # Opt-in M3 dims (fixtures / processes / arches) default off so YAML stays byte-stable.
  languageMatrixPlan =
    {
      pythonOn ? false,
      rustOn ? false,
      goOn ? false,
      javascriptOn ? false,
      python ? emptyPython,
      rust ? emptyRust,
      go ? emptyGo,
      javascript ? emptyJavascript,
      strategy ? { },
      # Empty → omit dimension (default language matrix unchanged).
      fixtures ? [ ],
      processes ? [ ],
      # Architectures whose runner profiles participate. Default x86_64-only.
      arches ? [ "x86_64" ],
      # Override profile catalog (still filtered by arches); null → built-in catalog.
      runnerProfiles ? null,
      # Override fixture catalog (services per fixture value); null → built-in.
      fixtureProfiles ? null,
      # Named expansion profile (pr / schedule / push); null = full matrix.
      expansionProfile ? null,
      # matrix: each cell runs git hooks; separate: one generated lint job;
      # external: the caller runs hooks. separate and external run only tests in cells.
      hooks ? "matrix",
    }:
    let
      baseProfiles = matrix.profilesForArches (
        if runnerProfiles != null then runnerProfiles else matrix.allRunnerProfiles
      ) arches;
      runners = matrix.runnerIds baseProfiles;
      anyLang = pythonOn || rustOn || goOn || javascriptOn;
      # Empty runners (e.g. arches = ["arm64"] instead of aarch64) would drop
      # every language cell; gha.render then emits emptyWorkflow and green-passes.
      # Fail plan construction instead of silently skipping enabled languages.
      checkedRunners =
        if anyLang && runners == [ ] then
          throw "versions.languageMatrixPlan: enabled language(s) selected no runner profiles (arches=${builtins.toJSON arches}); refusing empty matrix that would render as a green no-language workflow. Use catalog arch ids (x86_64, aarch64) or a non-empty runnerProfiles override."
        else
          runners;
      extraDims =
        lib.optionalAttrs (fixtures != [ ]) { fixture = fixtures; }
        // lib.optionalAttrs (processes != [ ]) { process = processes; };
      # Fixture/process values must resolve in their catalogs: an inert
      # dimension would run a postgres cell without postgres.
      effectiveFixtureProfiles =
        if fixtureProfiles != null then fixtureProfiles else matrix.defaultFixtureProfiles;
      provisionFixture =
        f: matrix.fixtureProvisioning { fixtureProfiles = effectiveFixtureProfiles; } { fixture = f; };
      checkedProvisioning =
        map provisionFixture fixtures ++ map (p: matrix.fixtureProvisioning { } { process = p; }) processes;
      # Fixture services become devenv options on the test command. The flag
      # string is computed per fixture in Nix and carried as the cell's
      # `fixture_args` matrix value, so every cell gets exactly its own
      # fixture's options: no guards, no duplicate flags when two fixtures touch
      # the same service, and each value renders with its real devenv type.
      # Processes have no CI provisioning shape yet (metadata only).
      fixtureOption =
        svc: k: v:
        let
          name = "services.${svc}.${k}";
        in
        if builtins.isBool v then
          "--option ${name}:bool ${if v then "true" else "false"}"
        else if builtins.isInt v then
          "--option ${name}:int ${toString v}"
        else if builtins.isFloat v then
          "--option ${name}:float ${builtins.toJSON v}"
        else if builtins.isString v then
          "--option ${name}:string ${lib.escapeShellArg v}"
        else if builtins.isPath v then
          "--option ${name}:path ${lib.escapeShellArg (toString v)}"
        else
          throw "versions.languageMatrixPlan: fixture service option '${name}' has an unsupported value type; use bool, int, float, string or path";
      fixtureFlags =
        f:
        let
          inherit (provisionFixture f) services;
        in
        lib.concatMap (svc: lib.mapAttrsToList (fixtureOption svc) services.${svc}) (
          lib.attrNames services
        );
      # Leading space per flag keeps the command template single-spaced for a
      # fixture that provisions nothing (e.g. "none").
      fixtureArgsFor = f: lib.concatMapStrings (flag: " " + flag) (fixtureFlags f);
      attachFixtureArgs =
        plan:
        if fixtures == [ ] then
          plan
        else
          plan
          // {
            jobs = lib.mapAttrs (
              _: job:
              job
              // {
                cells = map (
                  cell:
                  cell
                  // {
                    fixture_args = if cell ? fixture then fixtureArgsFor cell.fixture else "";
                  }
                ) (job.cells or [ ]);
              }
            ) plan.jobs;
          };
      # Reference the per-cell args in every devenv invocation (a no-op when no
      # fixtures participate, keeping the default YAML byte-identical).
      withFixtureArgs =
        command:
        if fixtures == [ ] then
          command
        else
          lib.replaceStrings [ "devenv " ] [ "devenv\${{ matrix.fixture_args }} " ] command;
      testCommand =
        command:
        if hooks == "matrix" then
          command
        else
          lib.replaceStrings
            [ " test" ]
            [
              " --option presets.ci.github_actions.language-matrix.runTestHooks:bool false test"
            ]
            command;
      lintLanguages =
        lib.optional pythonOn "python"
        ++ lib.optional rustOn "rust"
        ++ lib.optional goOn "go"
        ++ lib.optional (
          javascriptOn
          && lib.any (r: lib.elem r javascript.runtimes) [
            "nodejs"
            "bun"
          ]
        ) "javascript"
        ++ lib.optional (javascriptOn && lib.elem "deno" javascript.runtimes) "deno";
      lintCommand =
        "devenv "
        + lib.concatMapStrings (lang: "--option languages.${lang}.enable:bool true ") lintLanguages
        + "tasks run ci:language-matrix-lint";
      mkJob = _name: rows: command: {
        dimensions = {
          runner = checkedRunners;
        }
        // extraDims;
        seeds = rows;
        expansion = "cartesian";
        command = withFixtureArgs (testCommand command);
        strategy = {
          failFast = false;
        }
        // strategy;
      };
      # Force the empty-runners check at plan construction (not only when cells expand).
      full = builtins.seq checkedRunners (
        builtins.seq (builtins.deepSeq checkedProvisioning null) (
          attachFixtureArgs (
            matrix.plan {
              runnerProfiles = baseProfiles;
              fixtureProfiles = effectiveFixtureProfiles;
              jobs =
                lib.optionalAttrs pythonOn {
                  python =
                    mkJob "python" (pythonRows python)
                      "devenv --option languages.python.enable:bool true --option presets.ci.github_actions.language-matrix.pythonRuntime:string \${{ matrix.implementation }} --option presets.ci.github_actions.language-matrix.pythonRuntimeVersion:string \${{ matrix.version }} --option supported.python.min:string \${{ matrix.policy_min }} test";
                }
                // lib.optionalAttrs rustOn {
                  rust =
                    mkJob "rust" (rustRows rust)
                      "devenv --option languages.rust.enable:bool true --option languages.rust.channel:string \${{ matrix.channel }} --option languages.rust.version:string \${{ matrix.version }} --option supported.rust.min:string \${{ matrix.policy_min }} test";
                }
                // lib.optionalAttrs goOn {
                  go =
                    mkJob "go" (goRows go)
                      "devenv --option languages.go.enable:bool true --option languages.go.version:string \${{ matrix.version }} --option supported.go.min:string \${{ matrix.policy_min }} test";
                }
                // lib.optionalAttrs javascriptOn {
                  # Interpolated into gha.jobYaml after that string's indent strip. Body lines
                  # are already 8 spaces — same as `sudo mkdir` after jobYaml's 6-space strip.
                  # Trailing newline omitted: padJob would prefix that empty line with two spaces.
                  javascript = mkJob "javascript" (javascriptRows javascript) (
                    lib.removeSuffix "\n" ''
                      |
                              if [ "''${{ matrix.runtime }}" = nodejs ]; then
                                devenv --option languages.javascript.enable:bool true --option languages.javascript.package:pkg ''${{ matrix.pkg }} test
                              elif [ "''${{ matrix.runtime }}" = bun ]; then
                                devenv --option languages.javascript.enable:bool true --option languages.javascript.bun.enable:bool true test
                              else
                                devenv --option languages.javascript.enable:bool true --option languages.deno.enable:bool true test
                              fi
                    ''
                  );
                };
            }
          )
        )
      );
    in
    let
      selected = if expansionProfile == null then full else matrix.forProfile full expansionProfile;
    in
    if
      !(lib.elem hooks [
        "matrix"
        "separate"
        "external"
      ])
    then
      throw "versions.languageMatrixPlan: unknown hooks mode '${toString hooks}'; use matrix, separate or external"
    else if hooks == "separate" then
      selected
      // {
        lintJob = {
          name = "language-matrix-lint";
          command = lintCommand;
        };
      }
    else
      selected;

  # Cell → legacy report row (`os` label instead of runner profile id).
  cellToReportRow =
    plan: cell:
    let
      rawOs = cell.os or (gha.ghaOs plan cell);
      # Legacy report rows use string os (crossOs shape); flatten label lists.
      os =
        if builtins.isList rawOs then
          if lib.length rawOs == 1 then lib.head rawOs else lib.concatStringsSep "," rawOs
        else
          rawOs;
    in
    removeAttrs (cell // { inherit os; }) [
      "runner"
      "optional"
      "providers"
      "secrets"
      "env"
      "command"
      "commandProfile"
    ];

  withPolicyMin = min: map (row: row // { policy_min = min; });

  pythonRows =
    py:
    withPolicyMin py.min (
      lib.concatMap (
        impl:
        if !(lib.elem impl pythonImpls) then
          throw "versions.languageMatrixPlan: unknown Python implementation '${toString impl}'; use cpython or pypy"
        else
          map (version: {
            implementation = impl;
            inherit version;
            python_version = if impl == "pypy" then "pypy${cycleLabel version}" else version;
          }) (resolvedVersionsFor "python" py)
      ) (lib.unique py.implementations)
    );

  rustRows =
    rs:
    withPolicyMin rs.min (
      map (version: {
        channel = "stable";
        inherit version;
      }) (resolvedVersionsFor "rust" rs)
      ++ map (channel: {
        inherit channel;
        version = "latest";
      }) (lib.filter (c: c != "stable") rs.channels)
    );

  goRows =
    go: withPolicyMin go.min (map (version: { inherit version; }) (resolvedVersionsFor "go" go));

  javascriptRows =
    js:
    lib.concatMap (
      runtime:
      withPolicyMin js.${runtime}.min (
        map (version: {
          inherit runtime version;
          pkg = if runtime == "nodejs" then nodePackage version else "";
        }) (resolvedVersionsFor runtime js.${runtime})
      )
    ) js.runtimes;

  # Compat: YAML fragment for enabled language jobs (padded under `jobs:`).
  languageJobs =
    args:
    let
      rawJobs = gha.jobsYaml (languageMatrixPlan args);
    in
    if rawJobs == "" then "" else padJob rawJobs;

  # Language-shaped matrix inventory for stdlib.report / markers.ciMatrix.
  languageMatrixReport =
    args:
    let
      pythonOn = args.pythonOn or false;
      rustOn = args.rustOn or false;
      goOn = args.goOn or false;
      javascriptOn = args.javascriptOn or false;
      plan = languageMatrixPlan args;
      planReport = matrix.report plan;
      langRows = name: enabled: {
        inherit enabled;
        rows =
          if enabled then map (cell: cellToReportRow plan cell) (plan.jobs.${name}.cells or [ ]) else [ ];
      };
    in
    {
      inherit (planReport) empty;
      # GHA runner labels of the plan (arches- and override-aware), sorted so
      # the report is stable. Not the x86_64-only ubuntuRunners list.
      runners = lib.sort (a: b: a < b) planReport.runners;
      languages = {
        python = langRows "python" pythonOn;
        rust = langRows "rust" rustOn;
        go = langRows "go" goOn;
        javascript = langRows "javascript" javascriptOn;
      };
      # Additive: full MatrixPlan report for new consumers.
      plan = planReport;
    };

in
{
  inherit
    jsRuntimes
    pythonImpls
    rustChannels
    rustCompilers
    rustEditions
    rustEditionSince
    rustfmtEditionArgs
    rustEditionTooOld
    rustEditionBoundProblem
    ubuntuLts
    ubuntuRunners
    crossOs
    emptyPython
    emptyRust
    emptyGo
    emptyJavascript
    defaultRunnerIds
    matrixRow
    padJob
    jobYaml
    languageMatrixPlan
    languageJobs
    languageMatrixReport
    problems
    pythonRows
    rustRows
    goRows
    javascriptRows
    cellToReportRow
    withPolicyMin
    nodePackage
    ;
}
