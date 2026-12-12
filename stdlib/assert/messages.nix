# Locked MSG-* assert message catalog (megapack #203). Placeholders use {braces}.
{ lib }:
let
  docsUrlExec = "https://devenv-stdlib.github.io/devenv-stdlib/#exec-asserts-and-tempered-codebases";

  # Sentinels keep phase-1 substitution on the template shape only; values are inserted in phase 2.
  sentinel = name: "\u0001MSG_FMT_${name}_\u0001";

  collectPlaceholders =
    s:
    if !(lib.hasInfix "{" s) || !(lib.hasInfix "}" s) then
      [ ]
    else
      let
        afterFirst = lib.concatStringsSep "{" (lib.tail (lib.splitString "{" s));
        matched = builtins.match "([a-zA-Z0-9_]+)}(.*)" afterFirst;
      in
      if matched == null then
        [ ]
      else
        [ (builtins.elemAt matched 0) ] ++ collectPlaceholders (builtins.elemAt matched 1);

  placeholderValue =
    placeholders: name:
    if builtins.isString placeholders.${name} then
      placeholders.${name}
    else
      toString placeholders.${name};

  substitute =
    template: placeholders:
    let
      required = lib.unique (collectPlaceholders template);
      supplied = builtins.attrNames placeholders;
      missing = lib.subtractLists required supplied;
      names = lib.sort (a: b: a < b) required;
      withSentinels = lib.foldl' (
        acc: name: lib.replaceStrings [ "{${name}}" ] [ (sentinel name) ] acc
      ) template names;
      substituted = lib.foldl' (
        acc: name: lib.replaceStrings [ (sentinel name) ] [ (placeholderValue placeholders name) ] acc
      ) withSentinels names;
    in
    assert lib.assertMsg (
      missing == [ ]
    ) "MSG format: missing placeholder(s) for template: ${toString missing}";
    substituted;

  mk =
    {
      id,
      channel,
      template,
    }:
    {
      inherit id channel template;
      format = placeholders: substitute template placeholders;
    };

  entries = [
    (mk {
      id = "MSG-CFG-MISSING";
      channel = "error";
      template = "stdlib.assert.config: file not found: {path}";
    })
    (mk {
      id = "MSG-CFG-FORMAT";
      channel = "error";
      template = "stdlib.assert.config: unknown format {format} for {path}";
    })
    (mk {
      id = "MSG-CFG-PARSE";
      channel = "error";
      template = "stdlib.assert.config: failed to parse {format} file {path}: {detail}";
    })
    (mk {
      id = "MSG-CFG-LENS";
      channel = "error";
      template = "stdlib.assert.config: augeas lens {lens} failed for {path}: {detail}";
    })
    (mk {
      id = "MSG-CFG-AUGEAS-ROOT";
      channel = "error";
      template = "stdlib.assert.config: augeas root must be the project root (DEVENV_ROOT={root}); refusing default /";
    })
    (mk {
      id = "MSG-CFG-EXPECT";
      channel = "error";
      template = "stdlib.assert.config: {path}: expected {key} = {expected}, got {actual}";
    })
    (mk {
      id = "MSG-CFG-PRED";
      channel = "error";
      template = "stdlib.assert.config: {path}: predicate failed{optionalSuffix}";
    })
    (mk {
      id = "MSG-EXEC-DISABLED";
      channel = "warn";
      template = "stdlib.assert.exec: {n} command(s) configured but disabled (default off for security on a tempered codebase): {names}. Enable with stdlib.assert.exec.enable = true, devenv.local.nix, or STDLIB_ASSERT_EXEC_ENABLE=1. Why: {docsUrl}";
    })
    (mk {
      id = "MSG-EXEC-FAIL";
      channel = "error";
      template = "stdlib.assert.exec: {name} failed with exit code {code}";
    })
    (mk {
      id = "MSG-EXEC-ARGV";
      channel = "error";
      template = "stdlib.assert.exec: {name}: argv must be a non-empty list (shell strings are not allowed)";
    })
    (mk {
      id = "MSG-SKILL-MISSING";
      channel = "error";
      template = "stdlib.skills: required skill not installed: {skill} (expected under {root}/<namespace>/{skill})";
    })
    (mk {
      id = "MSG-SKILL-PACK-MISSING";
      channel = "error";
      template = "stdlib.skills: required skill pack not installed: {pack} (expected under {root})";
    })
    (mk {
      id = "MSG-CI-MATRIX-EMPTY";
      channel = "error";
      template = "stdlib.ci: language matrix has no runners for enabled languages";
    })
    (mk {
      id = "MSG-CI-OS";
      channel = "error";
      template = "stdlib.assert.ci: job {job} OS under test: expected {expected}, got {actual}";
    })
    (mk {
      id = "MSG-CI-SIZE";
      channel = "error";
      template = "stdlib.assert.ci: job {job} runner size: expected ≥ {cpu} vCPU / {memoryGiB} GiB, got {actualCpu} / {actualMemoryGiB}";
    })
    (mk {
      id = "MSG-CI-STEP-EMPTY";
      channel = "error";
      template = "stdlib.assert.ci: job {job} step {step}: must set uses or run";
    })
    (mk {
      id = "MSG-CI-STEP-INERT";
      channel = "error";
      template = "stdlib.assert.ci: job {job} step {step}: does nothing (empty, no-op, or always skipped)";
    })
    (mk {
      id = "MSG-REQ";
      channel = "error";
      template = "stdlib.assert.requires: preset {preset}: {detail}";
    })
    (mk {
      id = "MSG-DEP";
      channel = "error";
      template = "tools.{a}.enable requires tools.{b}.enable";
    })
    (mk {
      id = "MSG-MINVER";
      channel = "error";
      template = "stdlib.assert.minVersion: tools.{name}: installed {actual} < minVersion {required}";
    })
    (mk {
      id = "MSG-SUPPORTED";
      channel = "error";
      template = "stdlib.assert.supported: {lang}: {detail}";
    })
    (mk {
      id = "MSG-CATALOG-DUP";
      channel = "error";
      template = "stdlib.assert.catalog: duplicate tool name {name}";
    })
    (mk {
      id = "MSG-PKGS";
      channel = "error";
      template = "stdlib.assert.pkgs: linters.{name}.enable requires pkgs.{pkg} to exist";
    })
    (mk {
      id = "MSG-LOAD-DUP";
      channel = "error";
      template = "stdlib.assert.loader: duplicate leaf attrpath {path}";
    })
    (mk {
      id = "MSG-LOAD-INCLUDES";
      channel = "error";
      template = "stdlib.assert.loader: preset {preset}: invalid includes ({detail})";
    })
    (mk {
      id = "MSG-LOAD-OVERLAY";
      channel = "error";
      template = "stdlib.assert.loader: categories overlay collision: {detail}";
    })
    (mk {
      id = "MSG-LOAD-OBLIG";
      channel = "error";
      template = "stdlib.assert.loader: obligation id collides with pin: {id}";
    })
    (mk {
      id = "MSG-IMPORT-GUARD";
      channel = "error";
      template = "stdlib.assert.import-guard: forbidden relative stdlib import: {path}";
    })
    (mk {
      id = "MSG-SKILLS-LOCK";
      channel = "error";
      template = "stdlib.assert.skills-lock: installed skills do not match skills.lock.json ({detail})";
    })
    (mk {
      id = "MSG-OBLIG-OPEN";
      channel = "error";
      template = "stdlib.policy: open obligations (warn): {ids}";
    })
  ];

  softObligTemplate = "stdlib.policy: open obligations (warn): {ids}";

  catalog = builtins.listToAttrs (map (e: lib.nameValuePair e.id e) entries);

  obligOpen = catalog."MSG-OBLIG-OPEN" // {
    softTemplate = softObligTemplate;
    # Strict path uses policy.openMessage at fire sites (multiline; not a single template row).
    formatSoft = placeholders: substitute softObligTemplate placeholders;
  };

  catalogWithOblig = catalog // {
    MSG-OBLIG-OPEN = obligOpen;
  };
in
{
  inherit docsUrlExec;
  catalog = catalogWithOblig;
  # Alias fire sites: stdlib."assert".messages.MSG-DEP → same as catalog.MSG-DEP
}
// catalogWithOblig
