# A thin preset may name a tool that the current host did not load (for
# example a consumer preset whose tools directory was not passed to
# stdlib.devenv.load). The loader must say so instead of silently dropping it.
{
  categoryPolicy = false;
  defaultEnable = true;
  when = _: true;
  tools = [
    [
      "ghost"
      "tool"
    ]
  ];
}
