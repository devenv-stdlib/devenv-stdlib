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

  testLeafUnknownFieldHints = {
    expr =
      leaf.unknownFieldHints
        [
          "name"
          "install"
          "project"
        ]
        [
          "name"
          "instal"
          "projects"
          "bogus"
        ];
    expected = [
      "instal (did you mean install?)"
      "projects (did you mean project?)"
      "bogus"
    ];
  };

  testLeafCheckFields = {
    expr =
      let
        check = leaf.checkFields {
          what = "tool";
          file = "demo.nix";
          known = [ "name" ];
        };
      in
      {
        ok = check { name = "demo"; };
        bad =
          (builtins.tryEval (check {
            name = "demo";
            extra = true;
          })).success;
      };
    expected = {
      ok = {
        name = "demo";
      };
      bad = false;
    };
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
