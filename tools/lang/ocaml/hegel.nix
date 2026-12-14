# Hegel for OCaml: property-based tests with the hegel opam package and
# its ppx_hegel_generator / ppx_hegel_test PPX rewriters.
# Hegel is a library, not a CLI: the project pulls it with opam, so this
# leaf installs nothing and only gates the preset on the language.
_: {
  name = "hegel-ocaml";
  category = "lang.ocaml";
  description = "Hegel property-based testing for OCaml (opam: hegel, ppx_hegel_test)";
  install.kind = "project";
  requiresSkills = [ "hegel" ];
}
