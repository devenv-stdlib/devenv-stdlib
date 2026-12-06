# Example preset compositions

Framework presets are **tool-sized** and namespaced by category (`presets/python/lint/ruff.nix` → `python.lint.ruff`). Larger stacks — “give me a full Python setup” — belong in the consumer repo or community compositions.

This directory documents compositions. Files here are **not** loaded by `modules/devenv.nix`. Copy the pattern into your own preset root as a thin declaration that lists tool attrpath refs:

```nix
{ tools, ... }:
{
  path = [ "my" "python" ];
  tools = [
    tools.python.lint.ruff
    tools.python.lint.pyright
  ];
}
```

See `python.nix` for a worked language example.

## CI: anti-slop (PR quality)

Marketplace Actions stay **opt-in**. Enable the framework preset (same surface this
repo dogfoods in root `devenv.nix`):

```nix
presets.ci.github_actions.anti-slop.enable = true;
```

Run `devenv tasks run ci:update-anti-slop` (or `stdlib:update-generated`)
and commit `.github/workflows/pr-quality.yml`. See `ci-anti-slop.nix` and
[CI docs](../../docs/content/ci.md).

## CI: Aletheore (PR review)

See [`ci-aletheore.md`](ci-aletheore.md) ([Aletheore](https://www.aletheore.com) evidence-grounded PR diffs; paid plans on that site).
