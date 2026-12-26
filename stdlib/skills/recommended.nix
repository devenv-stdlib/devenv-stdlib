# Recommended agent skills shipped to every consumer of stdlib.devenv.load.
# Enable them with stdlib.skills.recommended.enable or skills.<name>.enable.
# Each entry must pass the audit in .github/workflows/skills-audit.yml.
[
  {
    name = "code-review";
    source = "mattpocock/skills";
    path = "skills/engineering/code-review";
  }
  {
    name = "devenv-languages";
    source = "devenv-stdlib/devenv-skills";
    path = "skills/devenv-languages";
  }
  {
    name = "devenv-setup";
    source = "devenv-stdlib/devenv-skills";
    path = "skills/devenv-setup";
  }
  {
    name = "devenv-troubleshooting";
    source = "devenv-stdlib/devenv-skills";
    path = "skills/devenv-troubleshooting";
  }
  {
    name = "tdd";
    source = "mattpocock/skills";
    path = "skills/engineering/tdd";
  }
  {
    name = "verification-before-completion";
    source = "obra/superpowers";
    path = "skills/verification-before-completion";
  }
]
