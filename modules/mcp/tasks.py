"""Pure helpers that turn devenv tasks into MCP tool definitions.

This module deliberately has no dependency on ``fastmcp`` so it can be
imported and unit-tested in a plain Python shell.
"""

from __future__ import annotations

import re
from typing import Any

MAX_TOOL_NAME = 64

# MCP tool names are restricted to [A-Za-z0-9_-]; collapse every other run of
# characters into a single underscore.
_INVALID_CHARS = re.compile(r"[^A-Za-z0-9_-]+")


def sanitize_tool_name(task_name: str, taken: set[str] | None = None) -> str:
    """Map a devenv task name to a unique, MCP-safe tool name.

    ``taken`` is the set of names already in use; collisions get a ``_2``,
    ``_3``, ... suffix while staying within :data:`MAX_TOOL_NAME` characters.
    The result is deterministic for a given input order.
    """
    taken = set() if taken is None else taken

    name = _INVALID_CHARS.sub("_", task_name).strip("_")
    if not name or name[0].isdigit():
        name = f"task_{name}"
    name = name[:MAX_TOOL_NAME]

    if name not in taken:
        return name

    suffix_number = 2
    while True:
        suffix = f"_{suffix_number}"
        candidate = name[: MAX_TOOL_NAME - len(suffix)] + suffix
        if candidate not in taken:
            return candidate
        suffix_number += 1


def tool_description(task: dict[str, Any]) -> str:
    """Return the task description, falling back to a generic sentence."""
    description = (task.get("description") or "").strip()
    if description:
        return description
    return f'Run the devenv task "{task.get("name", "")}".'


def index_tasks(tasks: list[dict[str, Any]]) -> dict[str, dict[str, Any]]:
    """Index tasks by sanitized tool name.

    Iteration follows the input order and passes the growing set of taken
    names to :func:`sanitize_tool_name`, so collisions are resolved
    deterministically. Entries without a name are skipped.
    """
    taken: set[str] = set()
    index: dict[str, dict[str, Any]] = {}

    for task in tasks:
        task_name = task.get("name")
        if not task_name:
            continue
        tool_name = sanitize_tool_name(task_name, taken)
        taken.add(tool_name)
        index[tool_name] = {
            "task": task_name,
            "description": tool_description(task),
            "task_type": task.get("type"),
        }

    return index


def diff_tools(
    current: dict[str, dict[str, Any]],
    desired: dict[str, dict[str, Any]],
) -> dict[str, list[str]]:
    """Compare the registered tools with the desired ones.

    Returns sorted ``added``/``removed``/``updated`` lists. A tool is
    ``updated`` when it exists on both sides but now describes a different
    task or has a different description. The task comparison matters because
    collision suffixes can shift a tool name onto another task when tasks are
    added or removed.
    """
    current_names = set(current)
    desired_names = set(desired)

    def signature(entry: dict[str, Any]) -> tuple[Any, Any]:
        return entry.get("task"), entry.get("description")

    return {
        "added": sorted(desired_names - current_names),
        "removed": sorted(current_names - desired_names),
        "updated": sorted(
            name
            for name in current_names & desired_names
            if signature(current[name]) != signature(desired[name])
        ),
    }
