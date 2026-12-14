# Templates vendored from github/gitignore (CC0) under ./templates, mapped to
# devenv language and service ids (stdlib/devenv-supported.nix).
#
# A language or service contributes its template only while it is available
# (languages.<id>.enable or stdlib.categories.policies.<id>.available, see
# stdlib/category-policy.nix). A language enabled only by another language's
# devenv module does not count (stdlib/private/language-availability.nix); the
# service rule is unchanged. An id with no mapping contributes nothing.
#
# Template files are read with builtins.readFile at eval time. Update them by
# replacing ./templates from a fresh github/gitignore clone; see README.md.
{
  # devenv language id → vendored template (file stem under ./templates).
  languages = {
    ansible = "Ansible";
    c = "C";
    clojure = "Clojure";
    cplusplus = "C++";
    dart = "Dart";
    deno = "Deno";
    dotnet = "Dotnet";
    elixir = "Elixir";
    elm = "Elm";
    erlang = "Erlang";
    fortran = "Fortran";
    gleam = "Gleam";
    go = "Go";
    haskell = "Haskell";
    idris = "Idris";
    java = "Java";
    javascript = "Node";
    julia = "Julia";
    kotlin = "Kotlin";
    lean4 = "Lean";
    lua = "Lua";
    nim = "Nim";
    nix = "Nix";
    ocaml = "OCaml";
    opentofu = "OpenTofu";
    perl = "Perl";
    php = "Composer";
    purescript = "PureScript";
    python = "Python";
    r = "R";
    racket = "Racket";
    raku = "Raku";
    ruby = "Ruby";
    rust = "Rust";
    scala = "Scala";
    swift = "Swift";
    terraform = "Terraform";
    texlive = "TeX";
    typescript = "Node";
    v = "V";
    zig = "Zig";
  };

  # devenv service id → vendored template. Services are gated like languages
  # (services.<id>.enable or categories.policies."services.<id>".available).
  services = {
    redis = "Redis";
  };
}
