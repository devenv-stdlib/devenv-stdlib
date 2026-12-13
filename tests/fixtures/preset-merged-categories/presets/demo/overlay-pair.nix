# Selects two tools of an exactly-one category that only exists in a
# load.categories overlay: the preset registry must resolve the merged tree.
{ tools, ... }:
{
  path = [
    "demo"
    "overlay-pair"
  ];
  categoryPolicy = false;
  defaultEnable = false;
  when = _: true;
  tools = [
    tools.rnd.mock-a
    tools.rnd.mock-b
  ];
}
