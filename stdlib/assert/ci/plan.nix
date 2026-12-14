# Apply the CI asserts to a MatrixPlan at generate time: every declared job
# has cells and effective steps, and every cell's runner is a catalog entry
# that satisfies the job's OS / CPU / memory floors.
#
# `planSteps` is the dynamic step list the GHA backend renders for a job
# (attachment slots around the primary Test command), so the step assert sees
# exactly what generation would emit. `checkPlan` returns the plan unchanged on
# success, or throws the first MSG-* problem; callers force it by using the
# result.
{ lib }:
let
  messages = import ../messages.nix { inherit lib; };
  steps = import ./steps.nix { inherit lib; };
  runnerAsserts = import ./runners.nix { inherit lib; };
  attachments = import ../../ci/attachments.nix { inherit lib; };

  # Dynamic steps the GHA backend renders for one job, in render order.
  planSteps =
    plan: job:
    let
      attachmentPlan = plan.attachments or attachments.emptyPlan;
      slotted = attachments.bySlot attachmentPlan {
        provider = "github_actions";
        language = job.name or null;
      };
      stepOf =
        attachment:
        let
          bag = attachment.providers.github_actions or { };
        in
        {
          name = bag.name or attachment.id or "attachment";
        }
        // lib.optionalAttrs (bag ? uses) { inherit (bag) uses; }
        // lib.optionalAttrs (bag ? run) { inherit (bag) run; }
        // lib.optionalAttrs (bag ? "if") { "if" = bag."if"; };
      slotSteps = slot: map stepOf (slotted.${slot} or [ ]);
    in
    slotSteps "pre-toolchain"
    ++ slotSteps "pre-command"
    ++ [
      {
        name = "Test";
        run = job.command or "";
      }
    ]
    ++ slotSteps "post-command"
    ++ slotSteps "always";

  jobProblems =
    {
      plan,
      catalog ? null,
    }:
    name: job:
    let
      cells = job.cells or [ ];
      profileOf =
        id:
        if id == null then
          { }
        else
          (plan.runnerProfiles or { }).${id} or (throw (
            messages."MSG-CI-OS".format {
              job = name;
              expected = "a runner profile in the plan";
              actual = "'${id}'";
            }
          ));
      runnerProblemsFor =
        cell:
        runnerAsserts.runnerProblems (
          {
            job = name;
            runnerId = cell.runner or null;
            profile = profileOf (cell.runner or null);
            requires = job.requires or { };
          }
          // lib.optionalAttrs (catalog != null) { inherit catalog; }
        );
    in
    if cells == [ ] then
      # A declared job with no cells renders nothing: the whole job is empty.
      [ (messages."MSG-CI-MATRIX-EMPTY".format { }) ]
    else
      steps.stepProblems {
        job = name;
        steps = planSteps plan job;
      }
      ++ lib.concatMap runnerProblemsFor cells;

  # Every problem of the plan, as formatted MSG-* strings (job order, then
  # the job's own order). catalog: id -> entry override; null uses the shipped
  # runner catalog.
  planProblems =
    {
      plan,
      catalog ? null,
    }:
    let
      jobs = plan.jobs or { };
    in
    lib.concatMap (name: jobProblems { inherit plan catalog; } name jobs.${name}) (lib.attrNames jobs);

  checkPlan =
    args:
    let
      problems = planProblems {
        inherit (args) plan;
        catalog = args.catalog or null;
      };
    in
    if problems == [ ] then args.plan else throw (lib.head problems);
in
{
  inherit
    planSteps
    planProblems
    checkPlan
    ;
}
