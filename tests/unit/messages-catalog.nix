# Locked MSG-* template goldens (message-catalog / Spec Kit 009).
{ lib, stdlib, ... }:
let
  msgs = stdlib."assert".messages;
  docsUrl = "https://devenv-stdlib.github.io/devenv-stdlib/#exec-asserts-and-tempered-codebases";

  ids = lib.sort (a: b: a < b) (builtins.attrNames msgs.catalog);

  expectedChannels = {
    "MSG-CFG-AUGEAS-ROOT" = "error";
    "MSG-CFG-EXPECT" = "error";
    "MSG-CFG-FORMAT" = "error";
    "MSG-CFG-LENS" = "error";
    "MSG-CFG-MISSING" = "error";
    "MSG-CFG-PARSE" = "error";
    "MSG-CFG-PRED" = "error";
    "MSG-CATALOG-DUP" = "error";
    "MSG-CI-MATRIX-EMPTY" = "error";
    "MSG-CI-OS" = "error";
    "MSG-CI-SIZE" = "error";
    "MSG-CI-STEP-EMPTY" = "error";
    "MSG-CI-STEP-INERT" = "error";
    "MSG-DEP" = "error";
    "MSG-EXEC-ARGV" = "error";
    "MSG-EXEC-DISABLED" = "warn";
    "MSG-EXEC-FAIL" = "error";
    "MSG-IMPORT-GUARD" = "error";
    "MSG-LOAD-DUP" = "error";
    "MSG-LOAD-INCLUDES" = "error";
    "MSG-LOAD-OBLIG" = "error";
    "MSG-LOAD-OVERLAY" = "error";
    "MSG-MINVER" = "error";
    "MSG-OBLIG-OPEN" = "error";
    "MSG-PKGS" = "error";
    "MSG-REQ" = "error";
    "MSG-SKILL-MISSING" = "error";
    "MSG-SKILL-PACK-MISSING" = "error";
    "MSG-SKILLS-LOCK" = "error";
    "MSG-SUPPORTED" = "error";
  };

  mkChannelTest = id: {
    expr = msgs.catalog.${id}.channel;
    expected = expectedChannels.${id};
  };

  channelTests = lib.mapAttrs' (
    id: _: lib.nameValuePair "testMsgChannel_${id}" (mkChannelTest id)
  ) expectedChannels;

  expectedTemplates = {
    "MSG-CFG-MISSING" = "stdlib.assert.config: file not found: {path}";
    "MSG-CFG-FORMAT" = "stdlib.assert.config: unknown format {format} for {path}";
    "MSG-CFG-PARSE" = "stdlib.assert.config: failed to parse {format} file {path}: {detail}";
    "MSG-CFG-LENS" = "stdlib.assert.config: augeas lens {lens} failed for {path}: {detail}";
    "MSG-CFG-AUGEAS-ROOT" =
      "stdlib.assert.config: augeas root must be the project root (DEVENV_ROOT={root}); refusing default /";
    "MSG-CFG-EXPECT" = "stdlib.assert.config: {path}: expected {key} = {expected}, got {actual}";
    "MSG-CFG-PRED" = "stdlib.assert.config: {path}: predicate failed{optionalSuffix}";
    "MSG-EXEC-DISABLED" =
      "stdlib.assert.exec: {n} command(s) configured but disabled (default off for security on a tempered codebase): {names}. Enable with stdlib.assert.exec.enable = true, devenv.local.nix, or STDLIB_ASSERT_EXEC_ENABLE=1. Why: {docsUrl}";
    "MSG-EXEC-FAIL" = "stdlib.assert.exec: {name} failed with exit code {code}";
    "MSG-EXEC-ARGV" =
      "stdlib.assert.exec: {name}: argv must be a non-empty list (shell strings are not allowed)";
    "MSG-SKILL-MISSING" =
      "stdlib.skills: required skill not installed: {skill} (expected under {root}/<namespace>/{skill})";
    "MSG-SKILL-PACK-MISSING" =
      "stdlib.skills: required skill pack not installed: {pack} (expected under {root})";
    "MSG-CI-MATRIX-EMPTY" = "stdlib.ci: language matrix has no runners for enabled languages";
    "MSG-CI-OS" = "stdlib.assert.ci: job {job} OS under test: expected {expected}, got {actual}";
    "MSG-CI-SIZE" =
      "stdlib.assert.ci: job {job} runner size: expected ≥ {cpu} vCPU / {memoryGiB} GiB, got {actualCpu} / {actualMemoryGiB}";
    "MSG-CI-STEP-EMPTY" = "stdlib.assert.ci: job {job} step {step}: must set uses or run";
    "MSG-CI-STEP-INERT" =
      "stdlib.assert.ci: job {job} step {step}: does nothing (empty, no-op, or always skipped)";
    "MSG-REQ" = "stdlib.assert.requires: preset {preset}: {detail}";
    "MSG-DEP" = "tools.{a}.enable requires tools.{b}.enable";
    "MSG-MINVER" = "stdlib.assert.minVersion: tools.{name}: installed {actual} < minVersion {required}";
    "MSG-SUPPORTED" = "stdlib.assert.supported: {lang}: {detail}";
    "MSG-CATALOG-DUP" = "stdlib.assert.catalog: duplicate tool name {name}";
    "MSG-PKGS" = "stdlib.assert.pkgs: linters.{name}.enable requires pkgs.{pkg} to exist";
    "MSG-LOAD-DUP" = "stdlib.assert.loader: duplicate leaf attrpath {path}";
    "MSG-LOAD-INCLUDES" = "stdlib.assert.loader: preset {preset}: invalid includes ({detail})";
    "MSG-LOAD-OVERLAY" = "stdlib.assert.loader: categories overlay collision: {detail}";
    "MSG-LOAD-OBLIG" = "stdlib.assert.loader: obligation id collides with pin: {id}";
    "MSG-IMPORT-GUARD" = "stdlib.assert.import-guard: forbidden relative stdlib import: {path}";
    "MSG-SKILLS-LOCK" =
      "stdlib.assert.skills-lock: installed skills do not match skills.lock.json ({detail})";
    "MSG-OBLIG-OPEN" = "stdlib.policy: open obligations (warn): {ids}";
  };

  mkTemplateTest = id: {
    expr = msgs.catalog.${id}.template;
    expected = expectedTemplates.${id};
  };

  templateTests = lib.mapAttrs' (
    id: _: lib.nameValuePair "testMsgTemplate_${id}" (mkTemplateTest id)
  ) expectedTemplates;

in
channelTests
// templateTests
// {
  testMsgCatalogCoversAllIds = {
    expr = ids;
    expected = lib.sort (a: b: a < b) (builtins.attrNames expectedChannels);
  };

  testMsgExecDisabledTemplateHasDocsUrlPlaceholder = {
    expr = lib.hasInfix "{docsUrl}" msgs.catalog."MSG-EXEC-DISABLED".template;
    expected = true;
  };

  testMsgExecDisabledFormatInsertsDocsUrl = {
    expr = lib.hasInfix docsUrl (
      msgs.catalog."MSG-EXEC-DISABLED".format {
        n = "1";
        names = "check";
        docsUrl = msgs.docsUrlExec;
      }
    );
    expected = true;
  };

  testMsgCatalogChannelAndTemplateKeysAlign = {
    expr = builtins.attrNames expectedChannels;
    expected = builtins.attrNames expectedTemplates;
  };

  testMsgExecDisabledDocsUrlConstant = {
    expr = msgs.docsUrlExec;
    expected = docsUrl;
  };

  testMsgDepTemplateLocked = {
    expr = msgs.catalog."MSG-DEP".template;
    expected = "tools.{a}.enable requires tools.{b}.enable";
  };

  testMsgDepFormatExample = {
    expr = msgs.catalog."MSG-DEP".format {
      a = "foo";
      b = "bar";
    };
    expected = "tools.foo.enable requires tools.bar.enable";
  };

  testMsgCfgPredFormatOptionalSuffixEmpty = {
    expr = msgs.catalog."MSG-CFG-PRED".format {
      path = "cfg.json";
      optionalSuffix = "";
    };
    expected = "stdlib.assert.config: cfg.json: predicate failed";
  };

  testMsgCfgPredFormatOptionalSuffixSet = {
    expr = msgs.catalog."MSG-CFG-PRED".format {
      path = "cfg.json";
      optionalSuffix = " — bad value";
    };
    expected = "stdlib.assert.config: cfg.json: predicate failed — bad value";
  };

  testMsgCfgParseFormatDoesNotSubstituteInsideDetail = {
    expr = msgs.catalog."MSG-CFG-PARSE".format {
      format = "json";
      path = "cfg.json";
      detail = "unexpected {path}";
    };
    expected = "stdlib.assert.config: failed to parse json file cfg.json: unexpected {path}";
  };

  testMsgCfgExpectFormatAllowsBracesInActual = {
    expr = msgs.catalog."MSG-CFG-EXPECT".format {
      path = "cfg.json";
      key = "settings";
      expected = "[]";
      actual = "{}";
    };
    expected = "stdlib.assert.config: cfg.json: expected settings = [], got {}";
  };

  testMsgObligOpenSoftTemplate = {
    expr = msgs.catalog."MSG-OBLIG-OPEN".softTemplate;
    expected = "stdlib.policy: open obligations (warn): {ids}";
  };

  testMsgObligOpenFormatSoft = {
    expr = msgs.catalog."MSG-OBLIG-OPEN".formatSoft { ids = "commit.message"; };
    expected = "stdlib.policy: open obligations (warn): commit.message";
  };

  testMsgDepTopLevelAlias = {
    expr = msgs."MSG-DEP".template;
    expected = msgs.catalog."MSG-DEP".template;
  };

  testAssertMessagesExportedOnLib = {
    expr = builtins.hasAttr "messages" stdlib."assert";
    expected = true;
  };
}
