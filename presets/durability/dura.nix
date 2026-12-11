# dura preset: background snapshots of uncommitted work.
# Enabled by the dogfood bundle; the tool leaf owns the daemon process.
{ tools, ... }:
{
  path = [
    "durability"
    "dura"
  ];
  description = "dura — background snapshots of uncommitted changes for recovery.";
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.durability.dura ];
}
