# weave preset: put the weave CLI and its git merge driver on PATH.
# The tool leaf (tools/vcs/weave.nix) owns the pinned release; git wiring is
# stdlib.vcs.weave (defaults on when this preset applies).
{ tools, lib, ... }:
{
  path = [
    "vcs"
    "weave"
  ];
  description = "weave — entity-level git merge driver.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.vcs.weave ];
  project = {
    stdlib.vcs.weave.enable = lib.mkDefault true;
  };
}
