# docs trigger sources: which project files a docs preset keys on.
# A directory counts as present anywhere under the repo root; a named file
# counts at any depth (a nested README.md is still prose).
{
  # Omer's list plus conventional prose files. Root markdown covers docs.md
  # and SECURITY.md at the root without listing every name.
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
