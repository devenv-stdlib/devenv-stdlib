# The obligations of the contract: capabilities a project has to cover, each
# with an id (<family>.<capability>) and a rule for when it applies. A leaf
# covers one by listing the id under `provides`. Private: the ids are part of
# the contract, this file is not on the published attrset.
{ lib }:
let
  languageOn = name: cfg: ((cfg.languages or { }).${name} or { }).enable or false;

  always = _: true;
  whenLanguage = languageOn;
  whenAnyLanguage = names: cfg: lib.any (name: languageOn name cfg) names;

  obligation = id: applies: description: { inherit id applies description; };

  all = [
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
  ];

  ids = map (entry: entry.id) all;
in
{
  inherit all ids;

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
      leafLib = import ./leaf.nix { inherit lib; };
      hints = leafLib.unknownFieldHints ids provided;
    in
    if hints == [ ] then
      provided
    else
      throw "${what} ${toString file}: provides names unknown obligation(s): ${lib.concatStringsSep ", " hints}";
}
