# Opt-in SAST preset: enables the opengrep scanner tool.
# Attrpath: scanners.opengrep. The hook scans the whole tree with the pinned
# opengrep-rules (per-language rule dirs, ERROR severity only) and fails on
# findings. Opt-in: the ruleset is tuned for upstream rules, and a new rule
# can flag existing code without a code change on our side.
{ tools, ... }:
{
  path = [
    "scanners"
    "opengrep"
  ];
  description = "Opengrep static analysis (SAST) hook with the pinned opengrep-rules.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  # The applied preset is what covers the obligation (the hook it turns on).
  provides = [ "scanners.opengrep" ];
  tools = [ tools.scanners.opengrep ];
}
