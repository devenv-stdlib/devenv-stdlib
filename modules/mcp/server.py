#!/usr/bin/env python3
"""MCP server that exposes every devenv task of a project as a tool.

Runs over the HTTP transport as a devenv process. The project root and the
``devenv`` executable are resolved from arguments/environment because a
process started by devenv does not necessarily have ``devenv`` on ``PATH``.
"""

from __future__ import annotations

import argparse
import asyncio
import json
import logging
import os
import subprocess
import sys
import threading
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager
from typing import Any, Literal

# fastmcp comes from the devenv module (modules/mcp/default.nix), which the
# pyright hook environment does not have.
from fastmcp import FastMCP  # pyright: ignore[reportMissingImports]
from fastmcp.exceptions import ToolError  # pyright: ignore[reportMissingImports]
from fastmcp.tools import Tool  # pyright: ignore[reportMissingImports]

try:  # Imported as a package (``python -m modules.mcp.server``).
    from .tasks import diff_tools, index_tasks
except ImportError:  # Executed as a script (``python modules/mcp/server.py``).
    from tasks import diff_tools, index_tasks

logger = logging.getLogger("devenv-tasks-mcp")

INSTRUCTIONS = """\
This server exposes every devenv task of the current project as an MCP tool.

Use these tools to drive the project instead of invoking raw shell commands:
run builds, tests, linters, generators and installs through the matching
tool. Each tool accepts an optional ``mode`` argument:

- ``before`` (default): run the task together with its dependencies.
- ``single``: run only this task.
- ``after``: run the task and the tasks that depend on it.
- ``all``: run this task and everything connected to it.

Tool names are derived from task names, and each tool's description is the
task's own description (or a generic fallback).
"""

# Registry entry: tool name -> task name, description and the live Tool.
Registry = dict[str, dict[str, Any]]


def configure_logging(level: int = logging.INFO) -> None:
    """Send logs to stderr; stdout must stay clean for MCP traffic."""
    handler = logging.StreamHandler(sys.stderr)
    handler.setFormatter(
        logging.Formatter("%(asctime)s %(levelname)s %(name)s: %(message)s")
    )
    logger.addHandler(handler)
    logger.setLevel(level)
    logger.propagate = False


def load_tasks(project_root: str, devenv: str) -> list[dict[str, Any]] | None:
    """Return the project's tasks via ``devenv tasks list --json``.

    Returns ``None`` (after logging a warning) on any failure so callers can
    keep serving the previously known tool set.
    """
    try:
        result = subprocess.run(
            [devenv, "tasks", "list", "--json"],
            cwd=project_root,
            check=False,
            capture_output=True,
            text=True,
            timeout=60,
        )
    except (OSError, subprocess.SubprocessError) as exc:
        logger.warning("could not run %s tasks list: %s", devenv, exc)
        return None

    if result.returncode != 0:
        logger.warning(
            "%s tasks list exited with %s: %s",
            devenv,
            result.returncode,
            result.stderr.strip(),
        )
        return None

    try:
        tasks = json.loads(result.stdout)
    except json.JSONDecodeError as exc:
        logger.warning("could not parse devenv tasks JSON: %s", exc)
        return None

    if not isinstance(tasks, list):
        logger.warning("devenv tasks list did not return a JSON array")
        return None

    return tasks


def make_task_runner(
    task_name: str,
    project_root: str,
    devenv: str,
    semaphore: threading.BoundedSemaphore,
) -> Any:
    """Build the synchronous tool callable for one devenv task.

    The semaphore bounds how many tasks run at once across all tools. The
    callable raises :class:`ToolError` on a non-zero exit so MCP clients see
    the failure with the captured output.
    """

    def run(
        mode: Literal["before", "single", "after", "all"] = "before",
    ) -> str:
        """Run the devenv task and return its combined output."""
        command = [
            devenv,
            "tasks",
            "run",
            "--mode",
            mode,
            "--show-output",
            task_name,
        ]
        with semaphore:
            try:
                result = subprocess.run(
                    command,
                    cwd=project_root,
                    check=False,
                    capture_output=True,
                    text=True,
                )
            except OSError as exc:
                raise ToolError(f"could not start {devenv}: {exc}") from exc

        output = (result.stdout + result.stderr).strip()
        if result.returncode != 0:
            raise ToolError(
                f'devenv task "{task_name}" failed with exit code '
                f"{result.returncode}:\n{output}"
            )
        if not output:
            return f'devenv task "{task_name}" completed with exit code 0 (no output).'
        return output

    return run


def _build_tool(
    tool_name: str,
    description: str,
    task_name: str,
    project_root: str,
    devenv: str,
    semaphore: threading.BoundedSemaphore,
) -> Tool:
    runner = make_task_runner(task_name, project_root, devenv, semaphore)
    return Tool.from_function(runner, name=tool_name, description=description)


def reconcile(
    server: FastMCP,
    registry: Registry,
    tasks: list[dict[str, Any]],
    project_root: str,
    devenv: str,
    semaphore: threading.BoundedSemaphore,
) -> None:
    """Add, remove and update tools so the server matches ``tasks``.

    Every operation is isolated: one failing tool never stops the rest from
    being reconciled.
    """
    desired = index_tasks(tasks)
    changes = diff_tools(registry, desired)

    for tool_name in changes["removed"]:
        try:
            server.local_provider.remove_tool(tool_name)
        except Exception:
            logger.exception("failed to remove tool %s", tool_name)
        registry.pop(tool_name, None)
        logger.info("removed tool %s", tool_name)

    for tool_name in changes["updated"]:
        try:
            server.local_provider.remove_tool(tool_name)
        except Exception:
            logger.exception("failed to remove tool %s before update", tool_name)
        registry.pop(tool_name, None)

    for tool_name in changes["added"] + changes["updated"]:
        entry = desired[tool_name]
        try:
            tool = _build_tool(
                tool_name,
                entry["description"],
                entry["task"],
                project_root,
                devenv,
                semaphore,
            )
            server.local_provider.add_tool(tool)
        except Exception:
            logger.exception("failed to add tool %s", tool_name)
            continue
        registry[tool_name] = {
            "task": entry["task"],
            "description": entry["description"],
            "tool": tool,
        }
        action = "added" if tool_name in changes["added"] else "updated"
        logger.info("%s tool %s -> task %s", action, tool_name, entry["task"])


def make_lifespan(
    registry: Registry,
    project_root: str,
    devenv: str,
    semaphore: threading.BoundedSemaphore,
    poll_interval: float,
) -> Any:
    """Create the FastMCP lifespan that keeps the tool set in sync."""

    @asynccontextmanager
    async def lifespan(server: FastMCP) -> AsyncIterator[None]:
        tasks = await asyncio.to_thread(load_tasks, project_root, devenv)
        if tasks is not None:
            try:
                reconcile(server, registry, tasks, project_root, devenv, semaphore)
            except Exception:
                logger.exception("initial tool reconciliation failed")
        else:
            logger.warning(
                "initial task load failed; starting with no tools and retrying"
            )

        async def poll() -> None:
            while True:
                await asyncio.sleep(poll_interval)
                loaded = await asyncio.to_thread(load_tasks, project_root, devenv)
                if loaded is None:
                    continue
                try:
                    reconcile(server, registry, loaded, project_root, devenv, semaphore)
                except Exception:
                    logger.exception("failed to reconcile tools")

        poller = asyncio.create_task(poll())
        try:
            yield
        finally:
            poller.cancel()
            try:
                await poller
            except asyncio.CancelledError:
                pass

    return lifespan


def dump_tools(tasks: list[dict[str, Any]]) -> None:
    """Print the reconciled tool table as JSON (used by ``--dump-tools``)."""
    rows = [
        {
            "tool": tool_name,
            "task": entry["task"],
            "description": entry["description"],
        }
        for tool_name, entry in sorted(index_tasks(tasks).items())
    ]
    print(json.dumps(rows, indent=2))


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Expose devenv tasks as MCP tools over HTTP."
    )
    parser.add_argument(
        "--project-root",
        default=os.environ.get("DEVENV_ROOT") or os.getcwd(),
        help="Project root (defaults to $DEVENV_ROOT or the current directory).",
    )
    parser.add_argument("--host", default="127.0.0.1", help="HTTP bind host.")
    parser.add_argument("--port", type=int, default=8765, help="HTTP bind port.")
    parser.add_argument("--path", default="/mcp", help="HTTP endpoint path.")
    parser.add_argument(
        "--poll-interval",
        type=float,
        default=15.0,
        help="Seconds between task-list polls.",
    )
    parser.add_argument(
        "--devenv",
        default="devenv",
        help="Path to the devenv executable (default: %(default)s).",
    )
    parser.add_argument(
        "--max-concurrency",
        type=int,
        default=4,
        help="Maximum number of tasks running at once.",
    )
    parser.add_argument(
        "--dump-tools",
        action="store_true",
        help="Print the reconciled tool table as JSON and exit.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    configure_logging()

    project_root = os.path.abspath(args.project_root)

    if args.dump_tools:
        tasks = load_tasks(project_root, args.devenv)
        if tasks is None:
            logger.error("could not load tasks from %s", project_root)
            return 1
        dump_tools(tasks)
        return 0

    semaphore = threading.BoundedSemaphore(args.max_concurrency)
    registry: Registry = {}
    lifespan = make_lifespan(
        registry,
        project_root,
        args.devenv,
        semaphore,
        args.poll_interval,
    )
    server = FastMCP(
        name="devenv-tasks",
        instructions=INSTRUCTIONS,
        lifespan=lifespan,
    )

    logger.info(
        "serving devenv tasks from %s on http://%s:%s%s",
        project_root,
        args.host,
        args.port,
        args.path,
    )
    server.run(
        transport="http",
        host=args.host,
        port=args.port,
        path=args.path,
        show_banner=False,
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
