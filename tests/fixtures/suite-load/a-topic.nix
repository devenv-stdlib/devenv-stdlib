# A topic that reads the shared harness arguments, not just plain Nix.
{ contains, lib, ... }:
{
  testA = {
    expr = contains "x" "abcx" && lib.isString "s";
    expected = true;
  };
}
