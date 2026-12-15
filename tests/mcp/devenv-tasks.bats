#!/usr/bin/env bats
# modules/mcp/tasks.py: pure helpers turning devenv tasks into MCP tools.

setup() {
  command -v python3 >/dev/null || skip "python3 not installed"
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  TASKS="$REPO_DIR/modules/mcp/tasks.py"
  [ -f "$TASKS" ] || skip "modules/mcp/tasks.py not found"
}

# py <code>: run <code> in a fresh interpreter with tasks.py loaded as
# `tasks` (by absolute path, so the cwd does not matter) and an
# `eq(actual, expected)` assertion helper available.
py() {
  run python3 -c '
import importlib.util
import sys

spec = importlib.util.spec_from_file_location("tasks", sys.argv[1])
tasks = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tasks)

def eq(actual, expected):
    assert actual == expected, f"expected {expected!r}, got {actual!r}"

exec(sys.argv[2], {"tasks": tasks, "eq": eq})
' "$TASKS" "$1"
}

@test "sanitize_tool_name maps namespaced task names" {
  py '
eq(tasks.sanitize_tool_name("ci:update-actionlint"), "ci_update-actionlint")
eq(tasks.sanitize_tool_name("devenv:container:copy"), "devenv_container_copy")
eq(tasks.sanitize_tool_name("my-task_name"), "my-task_name")
'
  [ "$status" -eq 0 ]
}

@test "sanitize_tool_name replaces spaces, dots and slashes" {
  py '
eq(tasks.sanitize_tool_name("build docs/index.html"), "build_docs_index_html")
eq(tasks.sanitize_tool_name("test.foo/bar baz"), "test_foo_bar_baz")
eq(tasks.sanitize_tool_name("a::b"), "a_b")
'
  [ "$status" -eq 0 ]
}

@test "sanitize_tool_name prefixes names that start with a digit" {
  py '
eq(tasks.sanitize_tool_name("2fa:check"), "task_2fa_check")
eq(tasks.sanitize_tool_name("123"), "task_123")
'
  [ "$status" -eq 0 ]
}

@test "sanitize_tool_name falls back for empty or symbolic names" {
  py '
eq(tasks.sanitize_tool_name(""), "task_")
eq(tasks.sanitize_tool_name(":::"), "task_")
eq(tasks.sanitize_tool_name("..."), "task_")
'
  [ "$status" -eq 0 ]
}

@test "sanitize_tool_name truncates to MAX_TOOL_NAME" {
  py '
eq(tasks.MAX_TOOL_NAME, 64)
eq(tasks.sanitize_tool_name("a" * 100), "a" * 64)
'
  [ "$status" -eq 0 ]
}

@test "sanitize_tool_name resolves collisions with numeric suffixes" {
  py '
eq(tasks.sanitize_tool_name("deploy"), "deploy")
eq(tasks.sanitize_tool_name("deploy", {"deploy"}), "deploy_2")
eq(tasks.sanitize_tool_name("deploy", {"deploy", "deploy_2"}), "deploy_3")
'
  [ "$status" -eq 0 ]
}

@test "collision suffixes stay within MAX_TOOL_NAME and stay unique" {
  py '
base = "a" * tasks.MAX_TOOL_NAME
taken = {base}
names = []
for _ in range(3):
    name = tasks.sanitize_tool_name(base, taken)
    assert len(name) <= tasks.MAX_TOOL_NAME, name
    assert name not in taken, name
    taken.add(name)
    names.append(name)
eq(names, ["a" * 62 + "_2", "a" * 62 + "_3", "a" * 62 + "_4"])
'
  [ "$status" -eq 0 ]
}

@test "tool_description uses the trimmed task description" {
  py '
eq(tasks.tool_description({"name": "docs:build", "description": "  Build the docs  "}), "Build the docs")
'
  [ "$status" -eq 0 ]
}

@test "tool_description falls back when the description is missing or blank" {
  py '
fallback = "Run the devenv task \"docs:build\"."
eq(tasks.tool_description({"name": "docs:build"}), fallback)
eq(tasks.tool_description({"name": "docs:build", "description": ""}), fallback)
eq(tasks.tool_description({"name": "docs:build", "description": "  \n\t "}), fallback)
'
  [ "$status" -eq 0 ]
}

@test "index_tasks maps tool names to task entries" {
  py '
index = tasks.index_tasks([
    {"name": "devenv:build", "description": "Build it", "type": "process"},
    {"name": "docs:serve"},
])
eq(sorted(index), ["devenv_build", "docs_serve"])
eq(index["devenv_build"], {"task": "devenv:build", "description": "Build it", "task_type": "process"})
eq(index["docs_serve"]["task"], "docs:serve")
eq(index["docs_serve"]["description"], "Run the devenv task \"docs:serve\".")
eq(index["docs_serve"]["task_type"], None)
'
  [ "$status" -eq 0 ]
}

@test "index_tasks skips entries without a name" {
  py '
index = tasks.index_tasks([
    {"description": "anonymous"},
    {"name": ""},
    {"name": "kept"},
])
eq(sorted(index), ["kept"])
'
  [ "$status" -eq 0 ]
}

@test "index_tasks resolves sanitized collisions deterministically" {
  py '
index = tasks.index_tasks([
    {"name": "ci:test", "description": "first"},
    {"name": "ci.test", "description": "second"},
    {"name": "ci test", "description": "third"},
])
eq(sorted(index), ["ci_test", "ci_test_2", "ci_test_3"])
eq([index[name]["task"] for name in ("ci_test", "ci_test_2", "ci_test_3")], ["ci:test", "ci.test", "ci test"])
'
  [ "$status" -eq 0 ]
}

@test "diff_tools reports added, removed and updated tools" {
  py '
current = {
    "build": {"description": "old build"},
    "lint": {"description": "lint"},
    "gone": {"description": "gone"},
}
desired = {
    "build": {"description": "new build"},
    "lint": {"description": "lint"},
    "new": {"description": "new"},
}
eq(tasks.diff_tools(current, desired), {
    "added": ["new"],
    "removed": ["gone"],
    "updated": ["build"],
})
'
  [ "$status" -eq 0 ]
}

@test "diff_tools sorts each list" {
  py '
current = {"z": {"description": "z"}, "b": {"description": "b"}, "m": {"description": "m"}}
desired = {"a": {"description": "a"}, "c": {"description": "c"}, "z": {"description": "changed"}}
diff = tasks.diff_tools(current, desired)
eq(diff["added"], ["a", "c"])
eq(diff["removed"], ["b", "m"])
eq(diff["updated"], ["z"])
'
  [ "$status" -eq 0 ]
}

@test "diff_tools updates tools whose task or description changed" {
  py '
eq(tasks.diff_tools({"docs": {"description": "Build docs", "extra": 1}}, {"docs": {"description": "Build docs", "extra": 2}}), {"added": [], "removed": [], "updated": []})
eq(tasks.diff_tools({"docs": {}}, {"docs": {}}), {"added": [], "removed": [], "updated": []})
eq(tasks.diff_tools({"docs": {}}, {"docs": {"description": "Build docs"}})["updated"], ["docs"])
# A collision suffix can move a tool name onto a different task while the
# description stays the same; the tool must still be rebuilt.
eq(tasks.diff_tools(
    {"ci_test": {"task": "ci:test", "description": "same"}},
    {"ci_test": {"task": "ci.test", "description": "same"}},
)["updated"], ["ci_test"])
'
  [ "$status" -eq 0 ]
}
