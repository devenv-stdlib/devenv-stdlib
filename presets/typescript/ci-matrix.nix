# TypeScript enabled directly always enters the CI matrix. When TypeScript is
# available only through a category policy override, it enters if JavaScript
# runtimes are configured.
{ lib, stdlib, ... }:
let
  typescriptPolicy = stdlib.categories.policy.policies.typescript;
in
{
  path = [
    "typescript"
    "ci-matrix"
  ];
  description = "Include TypeScript in the generated test.yml matrix.";
  when =
    cfg:
    typescriptPolicy.available cfg
    && (
      ((cfg.languages.typescript or { }).enable or false)
      || (lib.attrByPath [ "supported" "javascript" "runtimes" ] [ ] cfg) != [ ]
    );
  project.stdlib.lang.typescript.ciMatrix = true;
}
