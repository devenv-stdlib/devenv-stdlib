# Runner OS and size asserts (#300, #301): a job's runs-on is a runner
# catalog id, and the OS facts / CPU / memory floors it declares fit that entry.
#
# GHA has no native `os` key: the runner label list *is* the OS under test.
# The catalog (stdlib/ci/runners.nix) maps id -> { runsOn; os; arch; release?;
# distro?; cpu?; memory?; }, so the assert checks the id resolves and the
# entry satisfies the declared floors:
#   - os / distro / arch: equality;
#   - release: minimum (26.04 satisfies a 24.04 floor, not the reverse);
#   - cpu / memory: minimum (cores / GiB).
# Floors come from the runner profile metadata merged with an optional per-job
# `requires` attrset (requires wins). A runner id missing from the catalog
# fails closed with MSG-CI-OS; an undersized entry fails with MSG-CI-SIZE.
{ lib }:
let
  messages = import ../messages.nix { inherit lib; };
  runners = import ../../ci/runners.nix { inherit lib; };

  factKeys = [
    "os"
    "distro"
    "release"
    "arch"
  ];
  sizeKeys = [
    "cpu"
    "memory"
  ];
  keys = factKeys ++ sizeKeys;

  # Only the asserted keys, never null: an absent fact is not a floor.
  pick = attrs: lib.filterAttrs (name: value: lib.elem name keys && value != null) attrs;

  show = value: if value == null then "none" else toString value;

  describe =
    attrs:
    lib.concatStringsSep " " (lib.mapAttrsToList (name: value: "${name}=${show value}") (pick attrs));

  # Every runner problem of one job cell, as formatted MSG-* strings.
  # catalog: id -> entry; defaults to the shipped runner catalog.
  runnerProblems =
    {
      job ? "<job>",
      runnerId ? null,
      profile ? { },
      requires ? { },
      catalog ? runners.entries,
    }:
    let
      expected = pick profile // pick requires;
      entry = if runnerId != null && catalog ? ${runnerId} then catalog.${runnerId} else null;

      format =
        id: placeholders:
        messages.${id}.format (
          {
            inherit job;
          }
          // placeholders
        );

      membership =
        if runnerId == null then
          [
            (format "MSG-CI-OS" {
              expected = "a runner id from the runner catalog";
              actual = "none";
            })
          ]
        else if entry == null then
          [
            (format "MSG-CI-OS" {
              expected = "a runner id from the runner catalog";
              actual = "'${runnerId}'";
            })
          ]
        else
          [ ];

      releaseOk =
        entry != null
        && (entry.release or null) != null
        && lib.versionAtLeast entry.release (toString expected.release);

      badFact =
        name:
        expected ? ${name}
        && (if name == "release" then !releaseOk else (entry.${name} or null) != expected.${name});

      osMismatches =
        if entry == null then
          [ ]
        else
          let
            names = lib.filter badFact factKeys;
          in
          lib.optional (names != [ ]) (
            format "MSG-CI-OS" {
              expected = describe (lib.getAttrs names expected);
              actual = describe (lib.genAttrs names (name: entry.${name} or null));
            }
          );

      sizeMismatches =
        if entry == null then
          [ ]
        else
          let
            reqCpu = expected.cpu or null;
            reqMem = expected.memory or null;
            actualCpu = entry.cpu or 0;
            actualMemoryGiB = entry.memory or 0;
            cpuShort = reqCpu != null && actualCpu < reqCpu;
            memoryShort = reqMem != null && actualMemoryGiB < reqMem;
          in
          lib.optional (cpuShort || memoryShort) (
            format "MSG-CI-SIZE" {
              # An unrequested dimension is a zero floor, never the actual:
              # the message states what the job asked for.
              cpu = if reqCpu == null then 0 else reqCpu;
              memoryGiB = if reqMem == null then 0 else reqMem;
              inherit actualCpu actualMemoryGiB;
            }
          );
    in
    membership ++ osMismatches ++ sizeMismatches;

  # Fail closed on the first runner problem: true, or throw the MSG text.
  checkRunner =
    args:
    let
      problems = runnerProblems args;
    in
    if problems == [ ] then true else throw (lib.head problems);
in
{
  inherit
    runnerProblems
    checkRunner
    ;
}
