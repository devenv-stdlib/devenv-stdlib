import apply from "../content/apply.md?raw";
import agents from "../content/agents.md?raw";
import architecture from "../content/architecture.md?raw";
import bootstrap from "../content/bootstrap.md?raw";
import ci from "../content/ci.md?raw";
import contributing from "../content/contributing.md?raw";
import hooks from "../content/hooks.md?raw";
import languages from "../content/languages.md?raw";
import openspec from "../content/openspec.md?raw";
import overview from "../content/overview.md?raw";
import reference from "../content/reference.md?raw";
import skills from "../content/skills.md?raw";
import speckit from "../content/speckit.md?raw";
import stdlib from "../content/stdlib.md?raw";
import tools from "../content/tools.md?raw";
import { slug } from "./slug";

export type DocHeading = {
  id: string;
  title: string;
};

export type DocSection = {
  id: string;
  title: string;
  group: string;
  summary: string;
  source: string;
  headings: DocHeading[];
};

export type DocGroup = {
  id: string;
  title: string;
};

export const groups: DocGroup[] = [
  { id: "start", title: "Start here" },
  { id: "framework", title: "Framework" },
  { id: "workflows", title: "Workflows" },
  { id: "project", title: "Project" },
];

function headingsFrom(sectionId: string, source: string): DocHeading[] {
  return [...source.matchAll(/^## (.+)$/gm)].map((match) => {
    const title = match[1]
      .replace(/\[([^\]]+)\]\([^)]+\)/g, "$1")
      .replace(/[*`]/g, "");
    return { id: `${sectionId}-${slug(title)}`, title };
  });
}

function summaryFrom(source: string): string {
  const line = source
    .split("\n")
    .map((l) => l.trim())
    .find(
      (l) =>
        l.length > 0 &&
        !l.startsWith("#") &&
        !l.startsWith("```") &&
        !l.startsWith("|") &&
        !l.startsWith("- ") &&
        !l.startsWith("* ") &&
        !l.startsWith(">"),
    );
  return (line ?? "")
    .replace(/\[([^\]]+)\]\([^)]+\)/g, "$1")
    .replace(/[`*_]/g, "")
    .trim();
}

function section(
  group: string,
  id: string,
  title: string,
  source: string,
): DocSection {
  return {
    id,
    title,
    group,
    summary: summaryFrom(source),
    source,
    headings: headingsFrom(id, source),
  };
}

export const sections: DocSection[] = [
  section("start", "overview", "Overview", overview),
  section("start", "apply", "Consume the package", apply),
  section("start", "bootstrap", "Bootstrap", bootstrap),
  section("start", "architecture", "Architecture", architecture),
  section("framework", "stdlib", "Standard library", stdlib),
  section("framework", "tools", "Tools and CLI", tools),
  section("framework", "languages", "Languages and versions", languages),
  section("framework", "hooks", "Hooks and commits", hooks),
  section("framework", "ci", "CI and tests", ci),
  section("workflows", "agents", "Agent guide", agents),
  section("workflows", "skills", "Agent skills", skills),
  section("workflows", "openspec", "OpenSpec", openspec),
  section("workflows", "speckit", "Spec Kit", speckit),
  section("project", "reference", "Layout reference", reference),
  section("project", "contributing", "Contribution guide", contributing),
];
