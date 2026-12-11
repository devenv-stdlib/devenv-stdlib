# Language version policy, the toolchain catalog lookups and the CI matrix
# plan built from them. The implementation is split in two private helpers:
# versions-policy.nix (policy resolution) and versions-matrix.nix (MatrixPlan,
# language rows, YAML). Both import ./ci, so a store copy of this file needs
# the rest of stdlib/ beside it.
#
# The attribute paths below are public API (tests/unit/stdlib/api.nix).
{
  lib,
  catalog ? { },
}:
let
  policy = import ./private/versions-policy.nix { inherit lib catalog; };
  matrix = import ./private/versions-matrix.nix { inherit lib catalog; };
in
{
  inherit (policy)
    emptyPolicy
    parseVersion
    formatVersion
    enumerateRange
    rangeStepOk
    hasPatch
    omitsPatch
    matchesCycle
    findRelease
    catalogActive
    releaseUnsupported
    resolveFromCatalog
    expandExplicit
    resolvedVersions
    resolvedVersionsFor
    cycleLabel
    inRange
    boundProblems
    ;
  inherit (matrix)
    jsRuntimes
    pythonImpls
    rustChannels
    rustCompilers
    rustEditions
    rustEditionSince
    rustfmtEditionArgs
    rustEditionTooOld
    rustEditionBoundProblem
    ubuntuLts
    ubuntuRunners
    crossOs
    emptyPython
    emptyRust
    emptyGo
    emptyJavascript
    defaultRunnerIds
    matrixRow
    padJob
    jobYaml
    languageMatrixPlan
    languageJobs
    languageMatrixReport
    ;
  inherit (matrix)
    problems
    pythonRows
    rustRows
    goRows
    javascriptRows
    cellToReportRow
    withPolicyMin
    nodePackage
    ;
}
