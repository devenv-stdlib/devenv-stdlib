# #220: a consumer-owned unit suite that reads the consumer root by its custom name.
let
  tool = import <mono/tools/acme-ruff.nix>;
in
{
  testConsumerTool = {
    expr = tool.name;
    expected = "acme-ruff";
  };
}
