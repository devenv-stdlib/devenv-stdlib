# mr-boxington preset: enable the mbx Cargo build cache for this repository.
# Do not enable together with presets.rust.tuist (obligation
# cache.tuist-mr-boxington-exclusive). The tool leaf (tools/cache/mr-boxington.nix)
# owns the package, the PATH shim, the `mr-boxington:setup` task and the
# doctor/gc/stats tasks.
{ tools, ... }:
{
  path = [
    "cache"
    "mr-boxington"
  ];
  description = "mr-boxington (mbx) Cargo build cache for this repository.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.cache.mr-boxington ];
}
