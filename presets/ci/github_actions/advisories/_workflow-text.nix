# The scan command and the YAML body of .github/workflows/advisories.yml.
# Built as absolute lines (no indented ''-string) so the YAML stays aligned.
{ lib }:
{
  # One osv-scanner run over the checkout. excludes: directories, g:<glob> or
  # r:<regex>, as --experimental-exclude takes them. A project with no
  # lockfile passes.
  scanCommand =
    cfg:
    lib.concatStringsSep " " (
      [
        "osv-scanner"
        "scan"
        "source"
        "--recursive"
        "--allow-no-lockfiles"
      ]
      ++ lib.concatMap (path: [
        "--experimental-exclude"
        (lib.escapeShellArg path)
      ]) cfg.excludes
      ++ [ "." ]
    );

  # cfg: { schedule, excludes }
  workflowText =
    cfg:
    lib.concatStringsSep "\n" [
      "name: Dependency advisories"
      ""
      "permissions:"
      "  contents: read"
      ""
      # A schedule, not a pull request trigger: the result changes when an
      # advisory is published, with no change in the repository.
      "on:"
      "  schedule:"
      "    - cron: ${builtins.toJSON cfg.schedule}"
      "  workflow_dispatch:"
      ""
      "# devenv shell runs mise install; github: tools hit the GitHub API."
      "env:"
      "  MISE_GITHUB_TOKEN: \${{ github.token }}"
      ""
      "jobs:"
      "  advisories:"
      "    name: Dependency advisories (osv-scanner)"
      "    runs-on: ubuntu-24.04"
      "    steps:"
      "      - uses: actions/checkout@v4"
      "      - uses: cachix/install-nix-action@v31"
      "      - uses: cachix/cachix-action@v16"
      "        with:"
      "          name: devenv"
      "      - name: Install devenv"
      "        run: |"
      "          # Pin CLI to the locked modules rev (matches devenv.yaml require_version)."
      "          rev=\"$(jq -r '.nodes.devenv.locked.rev' devenv.lock)\""
      "          nix profile add \"github:cachix/devenv/\${rev}\""
      "      - name: Scan lockfiles for known advisories"
      "        run: devenv shell -- scan-advisories"
    ];
}
