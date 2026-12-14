# Exec asserts (#306): opt-in argv commands during load/eval, beside the tool
# `minVersion` probe. Argv only, one sandboxed derivation per command, no
# network in v1. `enable` is off by default; the exact env value "1" also
# enables, in impure evaluation only. No `enableInCI`: ambient CI does nothing.
#
# The pure helpers here keep one formula for the option module, the report
# (the single disabled warning) and the tool gate. `run` is the only part that
# builds anything, and only when a command is enabled.
{ lib }:
let
  messages = import ./messages.nix { inherit lib; };

  isArgv = argv: builtins.isList argv && argv != [ ] && lib.all builtins.isString argv;

  # A configured entry is an attrset { name; argv; }, a bare argv list, or a
  # mistake (a shell string). The name labels messages; a bare list is named
  # after its first word.
  entryOf =
    entry:
    if builtins.isAttrs entry then
      {
        name =
          if builtins.isString (entry.name or null) then
            entry.name
          else if isArgv (entry.argv or null) then
            builtins.head entry.argv
          else
            "<unnamed>";
        argv = entry.argv or null;
        packages = entry.packages or [ ];
      }
    else if builtins.isList entry then
      {
        name = if isArgv entry then builtins.head entry else "<unnamed>";
        argv = entry;
        packages = [ ];
      }
    else
      {
        name = "<unnamed>";
        argv = entry;
        packages = [ ];
      };

  # Derivation names allow a narrow alphabet; keep the entry name readable.
  safeName =
    name:
    lib.concatMapStrings (c: if builtins.match "[A-Za-z0-9._-]" c == null then "-" else c) (
      lib.stringToCharacters name
    );

  quotedArgv = argv: lib.concatMapStringsSep " " lib.escapeShellArg argv;

  # The sandbox script. The command's exit code is recorded instead of failing
  # the build, so the assertion can carry locked MSG-EXEC-FAIL. The derivation
  # is not fixed-output: the Nix sandbox grants it no network.
  scriptOf = argv: ''
    mkdir -p "$out"
    ${quotedArgv argv} > "$out/stdout" 2>&1
    code=$?
    printf '%s\n' "$code" > "$out/exit"
    # Always succeed: a non-zero command exit is MSG-EXEC-FAIL, not a raw
    # sandbox build failure.
    exit 0
  '';
in
rec {
  # Public: effective enable is the option or the exact env value "1".
  # The env path is impure (getEnv is empty in pure evaluation), and `CI` is
  # deliberately not consulted: there is no enableInCI.
  effectiveEnable =
    {
      enable ? false,
      getEnv ? builtins.getEnv,
    }:
    enable || getEnv "STDLIB_ASSERT_EXEC_ENABLE" == "1";

  # Public: the problem with one command's argv, or null. Argv is a non-empty
  # list of strings; a shell string is the common mistake.
  argvProblem =
    name: argv:
    if !(builtins.isList argv) || argv == [ ] || lib.any (a: !(builtins.isString a)) argv then
      messages."MSG-EXEC-ARGV".format { inherit name; }
    else
      null;

  # Public: configured names, deduplicated and sorted, for the one
  # MSG-EXEC-DISABLED warning.
  commandNames = commands: lib.sort (a: b: a < b) (lib.unique (map (e: (entryOf e).name) commands));

  # Public: the single MSG-EXEC-DISABLED warning over commands and gated
  # tool names, or null. One warning per evaluation, never one per entry.
  disabledWarning =
    { names, execEnabled }:
    let
      sorted = lib.sort (a: b: a < b) (lib.unique names);
    in
    if sorted == [ ] || execEnabled then
      null
    else
      messages."MSG-EXEC-DISABLED".format {
        n = builtins.length sorted;
        names = lib.concatStringsSep ", " sorted;
        docsUrl = messages.docsUrlExec;
      };

  # Public: the sandbox script. The command's exit code is recorded instead of
  # failing the build, so the assertion can carry locked MSG-EXEC-FAIL. The
  # derivation is not fixed-output: the Nix sandbox grants it no network.
  inherit scriptOf;

  # Public: run one argv command in the sandbox and read { code; output; }.
  # `build` injects the builder for tests (default pkgs.runCommandLocal).
  run =
    {
      pkgs,
      name,
      argv,
      packages ? [ ],
      build ? null,
    }:
    let
      entry = entryOf {
        inherit name argv;
      };
      problem = argvProblem entry.name entry.argv;
      builder =
        if build != null then
          build
        else if pkgs == null then
          null
        else
          pkgs.runCommandLocal or null;
      drv =
        if builder == null then
          null
        else
          builder "stdlib-exec-${safeName entry.name}" (
            if packages == [ ] then { } else { nativeBuildInputs = packages; }
          ) (scriptOf entry.argv);
    in
    if problem != null then
      throw problem
    else if builder == null then
      throw "stdlib.assert.exec: pkgs.runCommandLocal is required to run ${entry.name}"
    else
      {
        code = lib.toInt (lib.removeSuffix "\n" (builtins.readFile (drv + "/exit")));
        output = builtins.readFile (drv + "/stdout");
      };

  # Public: one devenv assertion row for a command. Exit 0 passes; a non-zero
  # exit fails with locked MSG-EXEC-FAIL.
  assertionOf =
    {
      pkgs,
      name,
      argv,
      packages ? [ ],
      build ? null,
    }:
    let
      result = run {
        inherit
          pkgs
          name
          argv
          packages
          build
          ;
      };
    in
    {
      assertion = result.code == 0;
      message = messages."MSG-EXEC-FAIL".format {
        inherit name;
        inherit (result) code;
      };
    };

  # The devenv module: the stdlib.assert.exec options and the argv / run
  # assertions. The single disabled warning is the report module's job, since
  # it also covers gated tools.
  module =
    {
      config,
      options,
      pkgs ? null,
      ...
    }:
    let
      cfg = config.stdlib."assert".exec;
      execEnabled = effectiveEnable { inherit (cfg) enable; };
      entries = map entryOf cfg.commands;
      argvAssertions = lib.concatMap (
        e:
        let
          problem = argvProblem e.name e.argv;
        in
        lib.optional (problem != null) {
          assertion = false;
          message = problem;
        }
      ) entries;
      runnable = lib.filter (e: argvProblem e.name e.argv == null) entries;
      runAssertions = lib.optionals execEnabled (
        map (
          e:
          assertionOf {
            inherit pkgs;
            inherit (e) name argv packages;
          }
        ) runnable
      );
    in
    {
      options.stdlib."assert".exec = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Allow asserts that execute a command during evaluation (tool
            `minVersion` probes and `stdlib.assert.exec.commands`). Off by
            default. STDLIB_ASSERT_EXEC_ENABLE=1 also enables in impure
            evaluation; there is no enableInCI, and CI=true alone does
            nothing. devenv.local.nix may set this option.
          '';
        };
        commands = lib.mkOption {
          type = lib.types.listOf lib.types.anything;
          default = [ ];
          description = ''
            Argv commands checked during load when exec asserts are enabled.
            An entry is `{ name; argv; packages ? [ ]; }` (or a bare argv
            list named after its first word). `argv` is a non-empty list of
            strings; a shell string fails with MSG-EXEC-ARGV. `packages` are
            the command's build inputs (PATH), since the sandbox starts bare.
            Configured-but-off commands warn once (MSG-EXEC-DISABLED) and do
            not run. A non-zero exit fails load with MSG-EXEC-FAIL. Commands
            run in the Nix sandbox: no network in v1.
          '';
        };
      };

      config = lib.mkIf (options ? assertions) {
        assertions = argvAssertions ++ runAssertions;
      };
    };
}
