# sbh preset: run the storage_ballast_helper daemon whenever Rust is
# available. Attrpath: cache.sbh.
#
# Rust is the trigger because cargo target/ trees are the build artifacts that
# fill a disk mid-build; sbh keeps a ballast reserve it can release under
# pressure. Like presets.docs.lint, this is default-on and the `when`
# condition is the whole decision — set presets.cache.sbh.enable = false to
# opt out, or tools.sbh.daemon = false to keep the CLI without the process.
#
# categoryPolicy = false keeps the preset unbound (cache is an organizational
# category and a default-on preset must not add a failing `requires` to
# strict consumers); the Rust gate is the explicit `when` below.
#
# The tool leaf (tools/cache/sbh.nix) owns the package, the devenv process,
# the config and the `sbh:doctor` / `sbh:status` tasks.
{ stdlib, tools, ... }:
let
  rustPolicy = stdlib.categories.policy.policies.rust;
in
{
  path = [
    "cache"
    "sbh"
  ];
  description = "sbh disk-pressure daemon when Rust is available.";
  categoryPolicy = false;
  defaultEnable = true;
  when = cfg: rustPolicy.available cfg;
  tools = [ tools.cache.sbh ];
}
