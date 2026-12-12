# A second topic, so the merged suite has more than one file in it.
{ lib, ... }:
{
  testB = {
    expr = lib.hasPrefix "ab" "abc";
    expected = true;
  };
}
