# stdlib.generate copy-if-changed helper.
{
  lib,
  ...
}:
let
  generate = import ../../../stdlib/generate.nix { inherit lib; };
  exec = generate.mkSyncFileExec {
    storePath = "/nix/store/eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee-example.yml";
    relPath = ".github/workflows/test.yml";
  };
  newlineExec = generate.mkEnsureTrailingNewlineExec { relPath = "example.lock"; };
  contains = needle: haystack: lib.hasInfix needle haystack;

  # No line may start with `;`: a multi-line fragment spliced before `; then`
  # produced invalid shell (the old ensure-newline defect).
  parses =
    script:
    lib.all (line: !(lib.hasPrefix ";" (lib.removePrefix " " (lib.removePrefix "\t" line)))) (
      lib.splitString "\n" script
    );
in
{
  testGenerateSyncFileExecHonorsDryRun = {
    expr = {
      hasDryRunFlag = contains "--dry-run" exec;
      hasCmp = contains "cmp -s" exec;
      hasDest = contains ".github/workflows/test.yml" exec;
      writesOnlyWhenNotDry = contains "wrote .github/workflows/test.yml" exec;
      dryRunExitsOne = contains "stale: .github/workflows/test.yml" exec;
      envOverride = contains "DEVENV_STDLIB_DRY_RUN" exec;
    };
    expected = {
      hasDryRunFlag = true;
      hasCmp = true;
      hasDest = true;
      writesOnlyWhenNotDry = true;
      dryRunExitsOne = true;
      envOverride = true;
    };
  };

  testGenerateEnsureTrailingNewline = {
    expr = {
      adds = generate.ensureTrailingNewline "{}" == "{}\n";
      keeps = generate.ensureTrailingNewline "{}\n" == "{}\n";
      empty = generate.ensureTrailingNewline "" == "";
    };
    expected = {
      adds = true;
      keeps = true;
      empty = true;
    };
  };

  testGenerateEnsureNewlineExecHonorsDryRun = {
    expr = {
      hasDryRunFlag = contains "--dry-run" newlineExec;
      hasDest = contains "example.lock" newlineExec;
      dryRunExitsOne = contains "stale: example.lock" newlineExec;
      appendsNewline = lib.hasInfix "printf '\\n'" newlineExec;
    };
    expected = {
      hasDryRunFlag = true;
      hasDest = true;
      dryRunExitsOne = true;
      appendsNewline = true;
    };
  };

  # Both writers are valid shell: the guard is a function call line, never a
  # `[ … ]` fragment whose closing line starts with `;`.
  testGenerateWritersAreValidShell = {
    expr = {
      sync = parses exec;
      newline = parses newlineExec;
      guardIsFunction = contains "dest_has_trailing_newline()" newlineExec;
      guardIsCalled = contains "if dest_has_trailing_newline \"$dest\"; then" newlineExec;
    };
    expected = {
      sync = true;
      newline = true;
      guardIsFunction = true;
      guardIsCalled = true;
    };
  };

  # Both writers take flags only: an unknown option or a positional argument
  # exits 2 before any write.
  testGenerateWritersRejectUnknownArguments = {
    expr = {
      syncOption = contains "unknown option: $arg" exec;
      syncPositional = contains "unexpected argument: $arg" exec;
      newlineOption = contains "unknown option: $arg" newlineExec;
      newlinePositional = contains "unexpected argument: $arg" newlineExec;
    };
    expected = {
      syncOption = true;
      syncPositional = true;
      newlineOption = true;
      newlinePositional = true;
    };
  };

  # mktemp creates 0600; without this every tracked generated file lost its
  # read bits. Existing targets keep their mode, new ones get the umask mode.
  testGenerateWritersPreserveTargetMode = {
    expr = {
      sync = contains "chmod --reference" exec && contains "umask" exec;
      newline = contains "chmod --reference" newlineExec && contains "umask" newlineExec;
    };
    expected = {
      sync = true;
      newline = true;
    };
  };

  # An empty file counts as up to date (ensureTrailingNewline "" = ""); adding
  # a newline would make every empty tracked file permanently stale.
  testGenerateEnsureNewlineEmptyFileIsUpToDate = {
    expr = contains "[ ! -s " newlineExec;
    expected = true;
  };
}
