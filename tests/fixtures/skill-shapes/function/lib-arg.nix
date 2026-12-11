# Declaration files may be functions of lib (and stdlib).
{ lib }:
[
  {
    name = "fn-one";
    source = "acme/skills";
    path = "skills/fn-one";
    description = lib.toUpper "from lib";
  }
]
