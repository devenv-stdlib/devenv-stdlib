# Vendored gitignore templates

`templates/` holds `.gitignore` files copied verbatim from
[github/gitignore](https://github.com/github/gitignore), which releases them
under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

- Source commit: `34e7fdd2349595fbbdfa2fb4958a1bd2fb0d9303` (2026-12-04)
- Layout upstream: a template is at the repository root, under `Global/`, or
  under `community/`. A stem found in more than one place resolves
  top-level first, then `community/`, then `Global/` (Racket exists twice;
  the top-level file is the one vendored). `catalog.nix` records only the
  template stem.
- Templates are data, not Nix modules: `stdlib/gitignore.nix` reads them with
  `builtins.readFile` at eval time. Do not format or edit them by hand.

To update, clone github/gitignore and re-copy the mapped stems (the mapping is
`catalog.nix`), then update the commit above. There is no network step in the
build or the tests.

`Ansible` and `Redis` come from `Global/`, `OpenTofu` and `V` from
`community/`; the rest are top-level files.
