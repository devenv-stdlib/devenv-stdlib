# Release-tracked stdlib version. includes/update/stdlib-version.sh rewrites
# `version` during semantic-release. apiVersion is the major component:
# a breaking change needs a `!` subject (`feat(stdlib)!:`) or a
# BREAKING CHANGE: footer. The conventionalcommits preset reads either and
# bumps the major, so apiVersion follows.
let
  version = "1.0.1";
in
{
  inherit version;
  apiVersion = builtins.head (builtins.split "\\." version);
}
