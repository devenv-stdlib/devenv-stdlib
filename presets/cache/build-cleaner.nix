# build-cleaner preset: put the build-cleaner CLI on PATH for this repository.
# The tool leaf (tools/cache/build-cleaner.nix) owns the package and the
# `build-cleaner:dry-run` task.
{ tools, ... }:
{
  path = [
    "cache"
    "build-cleaner"
  ];
  description = "build-cleaner — reclaim disk from build artifacts and caches in this repository.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.cache.build-cleaner ];
}
