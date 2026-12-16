# The obligations of the contract: capabilities a project has to cover, each
# with an id (<family>.<capability>) and a rule for when it applies. A leaf
# covers one by listing the id under `provides`. Private: the ids are part of
# the contract, this file is not on the published attrset.
#
# Consumers append ids through lib.devenv.load { obligations = [ … ]; } (#309):
# a declaration is { id = "<family>.<capability>"; applies ? cfg: bool;
# description ? "…"; } and joins the pin table for that load call only.
{ lib }:
let
  leafLib = import ./leaf.nix { inherit lib; };

  languageOn = name: cfg: ((cfg.languages or { }).${name} or { }).enable or false;

  always = _: true;
  whenLanguage = languageOn;
  whenAnyLanguage = names: cfg: lib.any (name: languageOn name cfg) names;

  tuistPresetApplied =
    cfg:
    let
      p = cfg.presets or { };
      r = p.rust or { };
      t = r.tuist or { };
    in
    (t.enable or false) && (t.result.applied or false);

  mrBoxingtonPresetApplied =
    cfg:
    let
      p = cfg.presets or { };
      c = p.cache or { };
      m = c.mr-boxington or { };
    in
    (m.enable or false) && (m.result.applied or false);

  whenTuistAndMrBoxingtonBothApplied = cfg: tuistPresetApplied cfg && mrBoxingtonPresetApplied cfg;

  obligation = id: applies: description: { inherit id applies description; };

  pinEntries = [
    (obligation "ci.pipeline" always "CI runs the project's checks on every change")
    (obligation "ci.tests" always "CI runs the project's tests")
    (obligation "nix.format" always "Nix files are formatted")
    (obligation "nix.lint" always "Nix files are linted")
    (obligation "commit.message" always "commit messages are checked")
    (obligation "secrets.scan" always "changes are scanned for secrets")
    (obligation "shell.lint" always "shell scripts are linted")
    (obligation "shell.format" always "shell scripts are formatted")
    (obligation "data.yaml" always "YAML files are checked")
    (obligation "data.toml" always "TOML files are checked")
    (obligation "data.json" always "JSON files are checked")
    (obligation "actions.lint" always "GitHub Actions workflows are linted")
    (obligation "text.typos" always "text is checked for misspellings")
    (obligation "text.prose" always "prose is linted")
    (obligation "hygiene.trailing-whitespace" always "trailing whitespace is removed")
    (obligation "hygiene.eof-newline" always "files end with a newline")
    (obligation "hygiene.large-files" always "unexpectedly large files are blocked")
    (obligation "hygiene.case-conflicts" always "file names that differ only in case are blocked")
    (obligation "hygiene.merge-conflicts" always "merge conflict markers are blocked")
    (obligation "docs.link-check" always "links in the docs are checked")
    (obligation "python.format" (whenLanguage "python") "Python code is formatted")
    (obligation "python.import-sort" (whenLanguage "python") "Python imports are sorted")
    (obligation "python.upgrade" (whenLanguage "python") "outdated Python syntax is flagged")
    (obligation "python.best-practices" (whenLanguage "python") "likely Python bugs are flagged")
    (obligation "python.types" (whenLanguage "python") "Python code is type-checked")
    (obligation "rust.format" (whenLanguage "rust") "Rust code is formatted")
    (obligation "rust.lint" (whenLanguage "rust") "Rust code is linted")
    (obligation "cache.tuist-mr-boxington-exclusive" whenTuistAndMrBoxingtonBothApplied
      "presets.rust.tuist and presets.cache.mr-boxington are not enabled together: mr-boxington prepends a cargo shim that shadows Tuist routing unless you disable one preset or waive with a reason"
    )
    (obligation "go.format" (whenLanguage "go") "Go code is formatted")
    (obligation "go.lint" (whenLanguage "go") "Go code is linted")
    (obligation "javascript.format" (whenLanguage "javascript") "JavaScript code is formatted")
    (obligation "javascript.lint" (whenLanguage "javascript") "JavaScript code is linted")
    (obligation "typescript.format" (whenLanguage "typescript") "TypeScript code is formatted")
    (obligation "typescript.lint" (whenLanguage "typescript") "TypeScript code is linted")
    (obligation "typescript.types" (whenLanguage "typescript") "TypeScript code is type-checked")
    (obligation "supply.advisories" (whenAnyLanguage [
      "python"
      "rust"
      "go"
      "javascript"
      "typescript"
    ]) "dependencies are checked against known advisories")
    # Applies only once the scanner is on and enforcing, so no existing
    # project gains an id; an opt-out leaves nothing to waive.
    (obligation "scanners.opengrep" (
      cfg: (cfg.tools.opengrep.enable or false) && (cfg.tools.opengrep.failOnFindings or true)
    ) "opengrep scan findings fail the build")
  ];

  # Fields a consumer extra declaration may set.
  extraFields = [
    "id"
    "applies"
    "description"
  ];

  # One table of obligations: the pin entries plus any consumer extras.
  mkTable = entries: rec {
    all = entries;
    ids = map (entry: entry.id) entries;

    # The obligations that apply to a project, given its config.
    applicable = cfg: lib.filter (entry: entry.applies cfg) all;

    # Returns `provided`, or throws when it names an id that is not an
    # obligation. `what` and `file` name the leaf in the message.
    checkProvides =
      {
        what,
        file,
      }:
      provided:
      let
        hints = leafLib.unknownFieldHints ids provided;
      in
      if hints == [ ] then
        provided
      else
        throw "${what} ${toString file}: provides names unknown obligation(s): ${lib.concatStringsSep ", " hints}";
  };

  pin = mkTable pinEntries;

  # One consumer declaration, checked. Returns the normalized entry, or
  # { problem = "…"; } when it cannot join the table.
  normalizeExtra =
    { what, file }:
    entry:
    if !(builtins.isAttrs entry) then
      {
        problem = "${what} ${file}: expected a declaration (an attrset with id), got a ${builtins.typeOf entry}";
      }
    else
      let
        hints = leafLib.unknownFieldHints extraFields (builtins.attrNames entry);
        id = entry.id or null;
        parts = if builtins.isString id then lib.splitString "." id else [ ];
      in
      if hints != [ ] then
        {
          problem = "${what} ${file}: unknown field(s): ${lib.concatStringsSep ", " hints}
Known fields: ${lib.concatStringsSep ", " extraFields}";
        }
      else if !(builtins.isString id) then
        {
          problem = "${what} ${file}: id must be a string like \"<family>.<capability>\"";
        }
      else if builtins.length parts != 2 || lib.any (part: part == "") parts then
        {
          problem = "${what} ${file}: id ${id} must be <family>.<capability>";
        }
      else if
        lib.elem (builtins.head parts) [
          "strict"
          "graceUntil"
          "today"
        ]
      then
        {
          problem = "${what} ${file}: id ${id}: ${builtins.head parts} is a global policy option, not a family";
        }
      else if
        lib.elem (builtins.elemAt parts 1) [
          "mode"
          "strict"
        ]
      then
        {
          problem = "${what} ${file}: id ${id}: ${builtins.elemAt parts 1} is a family knob, not a capability";
        }
      else if entry ? applies && !(builtins.isFunction entry.applies) then
        {
          problem = "${what} ${file}: ${id}: applies must be a function of config";
        }
      else if entry ? description && !(builtins.isString entry.description) then
        {
          problem = "${what} ${file}: ${id}: description must be a string";
        }
      else
        {
          inherit id;
          applies = entry.applies or (_: true);
          description = entry.description or "";
        };

  # What prevents appending `entries` to the pin table: shape problems (a
  # repeated extra id included), then id collisions with the pin. Each is
  # { kind = "shape"; message = "…"; } or { kind = "duplicate"; id = "…"; }
  # so the caller owns the MSG-* wording.
  extraProblems =
    {
      what ? "obligation",
      file ? "load.obligations",
    }:
    entries:
    let
      normalized = map (normalizeExtra { inherit what file; }) entries;
      shape = map (message: {
        kind = "shape";
        inherit message;
      }) (lib.filter (problem: problem != null) (map (entry: entry.problem or null) normalized));
      extraIds = map (entry: entry.id) (lib.filter (entry: !(entry ? problem)) normalized);
      pinClashes = lib.unique (lib.filter (id: lib.elem id pin.ids) extraIds);
      repeated = lib.unique (lib.filter (id: lib.count (other: other == id) extraIds > 1) extraIds);
    in
    shape
    ++ map (id: {
      kind = "duplicate";
      inherit id;
    }) pinClashes
    ++ map (id: {
      kind = "shape";
      message = "${what} ${file}: ${id} is listed twice";
    }) repeated;

  # The pin table plus consumer declarations. `onProblem` renders a problem
  # (the loader formats duplicates as MSG-LOAD-OBLIG).
  withExtra =
    {
      what ? "obligation",
      file ? "load.obligations",
      onProblem ? (
        problem:
        if problem.kind == "duplicate" then
          throw "${what} ${file}: duplicate obligation id: ${problem.id}"
        else
          throw problem.message
      ),
    }:
    entries:
    let
      problems = extraProblems { inherit what file; } entries;
    in
    if problems != [ ] then
      onProblem (builtins.head problems)
    else
      mkTable (pinEntries ++ map (normalizeExtra { inherit what file; }) entries);
in
pin
// {
  inherit
    extraFields
    extraProblems
    withExtra
    ;
}
