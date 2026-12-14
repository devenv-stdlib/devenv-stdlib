# Step-effect asserts (#298): a CI step must do something.
#
# A step does something when it sets a non-empty `uses` or `run`, is not always
# skipped, and its run script is not a no-op. Locked rules:
#   - empty: neither uses nor run is a non-empty string -> MSG-CI-STEP-EMPTY;
#   - always skipped: `if` is a literal falsy expression ("" / "0" / "false",
#     with or without a `${{ }}` wrapper);
#   - no-op run: every line is blank, a comment, or one of `true`, `:`,
#     `exit 0`.
# Anything undecidable offline (an `if` that depends on the event payload) is
# not inert: the assert only rejects what cannot have an effect.
{ lib }:
let
  messages = import ../messages.nix { inherit lib; };

  isNonEmptyString = value: builtins.isString value && lib.trim value != "";

  # GHA `if` expression without the optional `${{ }}` wrapper.
  unwrapIf =
    cond:
    let
      trimmed = lib.trim cond;
    in
    if lib.hasPrefix "\${{" trimmed && lib.hasSuffix "}}" trimmed then
      lib.trim (lib.removeSuffix "}}" (lib.removePrefix "\${{" trimmed))
    else
      trimmed;

  alwaysSkipped =
    cond:
    if builtins.isBool cond then
      !cond
    else if builtins.isInt cond then
      cond == 0
    else
      lib.elem (unwrapIf cond) [
        ""
        "0"
        "false"
      ];

  # One shell line that cannot have an effect.
  inertLine =
    line:
    let
      trimmed = lib.trim line;
    in
    trimmed == ""
    || lib.hasPrefix "#" trimmed
    || lib.elem trimmed [
      "true"
      ":"
      "exit 0"
    ];

  # A run script whose every line is inert (an empty run included).
  inertRun = run: lib.all inertLine (lib.splitString "\n" run);

  # Every step problem of a job, as formatted MSG-* strings (in step order).
  stepProblems =
    {
      job ? "<job>",
      steps,
    }:
    lib.concatLists (
      lib.imap0 (
        index: step:
        let
          label = step.name or "steps[${toString index}]";
          uses = step.uses or null;
          run = step.run or null;
          hasUses = isNonEmptyString uses;
          hasRun = isNonEmptyString run;
          format =
            id:
            messages.${id}.format {
              inherit job;
              step = label;
            };
          skipped = (step."if" or null) != null && alwaysSkipped step."if";
          doesSomething = hasUses || (hasRun && !(inertRun run));
        in
        if !hasUses && !hasRun then
          [ (format "MSG-CI-STEP-EMPTY") ]
        else if skipped || !doesSomething then
          [ (format "MSG-CI-STEP-INERT") ]
        else
          [ ]
      ) steps
    );

  # Fail closed on the first step problem: true, or throw the MSG text.
  checkSteps =
    args:
    let
      problems = stepProblems args;
    in
    if problems == [ ] then true else throw (lib.head problems);
in
{
  inherit
    stepProblems
    checkSteps
    ;
}
