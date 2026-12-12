# docs trigger sources: which project files a docs preset keys on.
# A directory or named file counts at the repo root and one level down
# (see _presence.nix, which does the scan).
{
  # Requested trigger list plus conventional prose files. Root markdown covers
  # docs.md and SECURITY.md at the root without listing every name.
  fileNames = [
    "README.md"
    "AGENTS.md"
    "CLAUDE.md"
    "CONTRIBUTING.md"
    "CHANGELOG.md"
  ];
  dirNames = [
    "docs"
    "documentation"
  ];
  # Markdown at the repository root also triggers (docs.md, SECURITY.md, ...).
  rootMarkdown = true;
}
