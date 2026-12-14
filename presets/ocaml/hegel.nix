# Opt-in Hegel: property-based tests for OCaml with the hegel opam package.
# when inherits ocaml category policy (languages.ocaml.enable or override).
{ tools, ... }:
{
  path = [
    "ocaml"
    "hegel"
  ];
  description = "Hegel property-based testing when OCaml is available.";
  defaultEnable = false;
  tools = [ tools.ocaml.hegel-ocaml ];
}
