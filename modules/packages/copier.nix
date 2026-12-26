# Copier with temporary update repositories matching the destination's Git
# object format, so `copier update` works in SHA-256 and SHA-1 projects.
{ pkgs }:
pkgs.copier.overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    ${pkgs.python3}/bin/python3 - <<'PY'
    from pathlib import Path

    path = Path("copier/_main.py")
    source = path.read_text()
    old = '        git = get_git()\n        git("init", retcode=None)\n        git("add", ".")'
    new = (
        "        git = get_git()\n"
        "        object_format = get_git(self.subproject.local_abspath)(\n"
        '            "rev-parse", "--show-object-format"\n'
        "        ).strip()\n"
        '        git("init", f"--object-format={object_format}", retcode=None)\n'
        '        git("add", ".")'
    )
    if source.count(old) == 1:
        path.write_text(source.replace(old, new))
    elif "get_git_object_format" not in source:
        raise SystemExit("Copier update initialization changed; check SHA-256 support")
    PY
  '';
})
