# Low-level GitHub Actions YAML fragments for the MatrixPlan renderer:
# YAML scalars, matrix rows and the step/attachment YAML builders.
{ lib }:
let
  matrixLib = import ../matrix.nix { inherit lib; };
  attachmentsLib = import ../attachments.nix { inherit lib; };

  ghaOs =
    plan: cell:
    let
      profileId = cell.runner or null;
      bag =
        if profileId == null then
          null
        else
          matrixLib.requireProviderBag {
            inherit (plan) runnerProfiles strict;
            provider = "github_actions";
            inherit profileId;
          };
      runs = if bag == null then null else bag.runs-on or null;
    in
    if runs == null then
      cell.os or (throw "ci.backends.github_actions: cell missing runner profile and os")
    else if builtins.isList runs then
      # Single-label lists stay scalars so matrix.os is string-typed for
      # actionlint/cache keys; multi-label lists stay arrays for runs-on.
      if runs == [ ] then
        throw "ci.backends.github_actions: empty runs-on for profile '${toString profileId}'"
      else if lib.length runs == 1 then
        lib.head runs
      else
        runs
    else
      runs;

  # Scalar runner identifier for job names and cache keys. Single-label runners
  # keep their label; multi-label runners use the profile id.
  runnerName =
    plan: cell:
    let
      os = ghaOs plan cell;
      profileId = cell.runner or null;
      bag =
        if profileId == null then
          null
        else
          matrixLib.profileRunsOn plan.runnerProfiles "github_actions" profileId;
    in
    if !(builtins.isList os) then
      os
    else if bag != null && (bag.runs-on or null) != null then
      toString profileId
    else
      lib.concatStringsSep "-" (map toString os);

  # Fields that must not appear in strategy.matrix.include rows.
  metaKeys = [
    "runner"
    "optional"
    "providers"
    "secrets"
    "env"
    "command"
    "commandProfile"
  ];

  rowAttrs =
    plan: cell:
    {
      # When true, keep a bool optional flag for per-cell continue-on-error.
      keepOptional ? false,
    }:
    let
      os = ghaOs plan cell;
      strip = if keepOptional then lib.filter (k: k != "optional") metaKeys else metaKeys;
      rest = removeAttrs cell strip;
      withOpt =
        if keepOptional then
          rest
          // {
            optional = cell.optional or false;
          }
        else
          rest;
    in
    {
      inherit os;
    }
    // removeAttrs withOpt [ "os" ]
    // {
      runner_name = runnerName plan cell;
    };

  matrixRow =
    attrs:
    let
      names = [ "os" ] ++ lib.filter (n: n != "os") (lib.attrNames attrs);
      # JSON encoding is YAML-safe for scalars (quotes, bools, numbers).
      fmt =
        name:
        let
          v = attrs.${name};
        in
        if builtins.isList v then
          "${name}: [${lib.concatStringsSep ", " (map builtins.toJSON v)}]"
        else
          "${name}: ${builtins.toJSON v}";
    in
    "        - ${fmt (lib.head names)}"
    + lib.concatMapStrings (name: "\n          ${fmt name}") (lib.tail names);

  padJob = text: "  " + lib.replaceStrings [ "\n" ] [ "\n  " ] (lib.removeSuffix "\n" text);

  # Emit run: as a block scalar when command is multiline (unless already `|…`).
  # Always JSON-quote other single-line commands so YAML `#` / `: ` cannot corrupt them.
  runYaml =
    command:
    if lib.hasPrefix "|" command then
      "run: ${command}"
    else if lib.hasInfix "\n" command then
      "run: |\n              ${lib.replaceStrings [ "\n" ] [ "\n              " ] command}"
    else
      "run: ${builtins.toJSON command}";

  # YAML-safe scalar (same toJSON approach as matrixRow).
  yamlScalar =
    raw:
    if builtins.isBool raw then
      (if raw then "true" else "false")
    else if builtins.isInt raw then
      toString raw
    else
      builtins.toJSON raw;

  # Only with:/env: values expand `secret:NAME`; run/uses/if never do.
  secretOrScalar =
    raw:
    if builtins.isString raw && lib.hasPrefix "secret:" raw then
      let
        name = lib.removePrefix "secret:" raw;
      in
      if builtins.match "[A-Za-z_][A-Za-z0-9_]*" name == null then
        throw "ci.backends.github_actions: invalid secret name in '${raw}'"
      else
        "\${{ secrets.${name} }}"
    else
      yamlScalar raw;

  # Format a with:/env: map. Secret *names* become ${{ secrets.NAME }} only.
  kvBlock =
    indent: attrs:
    lib.concatMapStrings (name: "\n${indent}${name}: ${secretOrScalar attrs.${name}}") (
      lib.attrNames attrs
    );

  # Attachment run: at post-dedent indent; single-line values are YAML-safe scalars.
  attachRunYaml =
    command:
    if lib.hasPrefix "|" command then
      "run: ${command}"
    else if lib.hasInfix "\n" command then
      "run: |\n        ${lib.replaceStrings [ "\n" ] [ "\n        " ] command}"
    else
      "run: ${yamlScalar command}";

  # One GHA step fragment at post-dedent indent (4 spaces before `-`).
  # padJob then adds +2. Secrets on the provider bag → env: NAME: ${{ secrets.NAME }}.
  attachmentStepYaml =
    attachment:
    let
      bag = attachment.providers.github_actions or { };
      stepName = bag.name or attachment.id or "attachment";
      slot = bag.slot or "pre-command";
      secrets = bag.secrets or [ ];
      withAttrs = bag."with" or { };
      envAttrs =
        (bag.env or { })
        // lib.listToAttrs (
          map (s: {
            name = s;
            value = "secret:${s}";
          }) secrets
        );
      # bag."if" is a bare GHA expression (no ${{ }}). Custom always-slot
      # conditions must keep always() — bare if gets an implicit success().
      ifClause =
        let
          custom = bag."if" or null;
        in
        if custom != null then
          if slot == "always" then "always() && (${custom})" else custom
        else if slot == "always" then
          "\${{ always() }}"
        else
          null;
      uses = bag.uses or null;
      run = bag.run or null;
      header =
        "    - name: ${yamlScalar stepName}"
        + (if ifClause == null then "" else "\n      if: ${yamlScalar ifClause}")
        + (
          if uses != null then
            "\n      uses: ${yamlScalar uses}"
          else if run != null then
            "\n      ${attachRunYaml run}"
          else
            throw "ci.backends.github_actions: attachment '${stepName}' needs uses or run"
        );
      withBlock = if withAttrs == { } then "" else "\n      with:" + kvBlock "        " withAttrs;
      envBlock = if envAttrs == { } then "" else "\n      env:" + kvBlock "        " envAttrs;
      # Explicit 4-space step indent (do not use '' strings — Nix strips common indent).
      artifactSteps = lib.concatMapStrings (
        art:
        let
          artName = art.id or art.name or "artifact";
          path = art.path or (throw "ci.backends.github_actions: artifact missing path");
        in
        "    - name: ${yamlScalar "Upload ${artName}"}\n"
        + "      if: \${{ always() }}\n"
        + "      uses: actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02 # v4\n"
        + "      with:\n"
        # upload-artifact@v4 names must be unique across the whole run.
        + "        name: ${yamlScalar "${artName}-\${{ github.job }}-\${{ strategy.job-index }}"}\n"
        + "        path: ${yamlScalar path}\n"
      ) (attachment.artifacts or [ ]);
    in
    header + withBlock + envBlock + "\n" + artifactSteps;

  slotStepsYaml = slotted: slot: lib.concatMapStrings attachmentStepYaml (slotted.${slot} or [ ]);

  # Standalone helper for host workflows — same step shape, keyed by slot.
  renderAttachments =
    attachmentPlan:
    {
      language ? null,
      forge ? null,
    }:
    let
      ctx = {
        provider = "github_actions";
        inherit language forge;
      };
      slotted = attachmentsLib.bySlot attachmentPlan ctx;
    in
    lib.listToAttrs (
      map (slot: {
        name = slot;
        value = slotStepsYaml slotted slot;
      }) attachmentsLib.slots
    );

in
{
  inherit
    matrixRow
    padJob
    ghaOs
    rowAttrs
    yamlScalar
    kvBlock
    runYaml
    secretOrScalar
    attachRunYaml
    attachmentStepYaml
    slotStepsYaml
    renderAttachments
    ;
}
