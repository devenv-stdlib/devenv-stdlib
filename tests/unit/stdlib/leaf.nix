# How the loader calls leaf functions (stdlib/leaf.nix).
{ lib, ... }:
let
  leaf = import ../../../stdlib/leaf.nix { inherit lib; };
  always = {
    lib = "lib";
    tools = "tools";
  };
  extra = {
    stdlib = "stdlib";
  };
in
{
  # A function that names no extra argument sees only what its kind always gets.
  testLeafCallKeepsLegacyArguments = {
    expr = leaf.call ({ lib, tools }: [
      lib
      tools
    ]) always extra;
    expected = [
      "lib"
      "tools"
    ];
  };

  testLeafCallPassesNamedExtra = {
    expr = leaf.call ({ stdlib, ... }: stdlib) always extra;
    expected = "stdlib";
  };

  # `@args` still carries every legacy argument, named or not.
  testLeafCallAlwaysReachesArgsBinding = {
    expr = leaf.call (
      { stdlib, ... }@args:
      [
        stdlib
        args.tools
      ]
    ) always extra;
    expected = [
      "stdlib"
      "tools"
    ];
  };

  testLeafCallPlainLambdaGetsEverything = {
    expr = builtins.attrNames (leaf.call (args: args) always extra);
    expected = [
      "lib"
      "stdlib"
      "tools"
    ];
  };
}
