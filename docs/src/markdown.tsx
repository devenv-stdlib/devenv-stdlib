import { Children, isValidElement, memo, useMemo, type ReactNode } from "react";
import type { Components } from "react-markdown";
import { createHighlighterCoreSync } from "@shikijs/core";
import bash from "@shikijs/langs/bash";
import nix from "@shikijs/langs/nix";
import githubLight from "@shikijs/themes/github-light";
import Markdown from "react-markdown";
import remarkGfm from "remark-gfm";
import { createJavaScriptRegexEngine } from "shiki/engine/javascript";
import { headingText, slug } from "./slug";

// Keep this list aligned with the lang imports above. Every fence the docs use
// should highlight; anything else falls back to a plain pre block.
const fenceLangs = ["bash", "nix"] as const;

function makeHighlighter() {
  try {
    return createHighlighterCoreSync({
      themes: [githubLight],
      langs: [bash, nix],
      engine: createJavaScriptRegexEngine(),
    });
  } catch (error) {
    console.error("docs: Shiki highlighter failed to start", error);
    return null;
  }
}

const highlighter = makeHighlighter();

function fenceLanguage(className: unknown): string | undefined {
  if (typeof className !== "string") {
    return undefined;
  }
  return /language-(\w+)/.exec(className)?.[1];
}

function langLabel(lang: string): string {
  return lang === "bash" ? "shell" : lang;
}

function CopyButton({ text }: { text: string }) {
  const copy = () => {
    void navigator.clipboard?.writeText(text).catch((error: unknown) => {
      console.error("docs: clipboard write failed", error);
    });
  };
  return (
    <button type="button" className="docs-code-copy" onClick={copy}>
      Copy
    </button>
  );
}

function CodeBlock({ lang, code }: { lang?: string; code: string }) {
  const html = useMemo(() => {
    if (!highlighter || !lang) {
      return null;
    }
    if (!fenceLangs.includes(lang as (typeof fenceLangs)[number])) {
      return null;
    }
    try {
      return highlighter.codeToHtml(code, { lang, theme: "github-light" });
    } catch (error) {
      console.error("docs: Shiki failed to highlight", lang, error);
      return null;
    }
  }, [lang, code]);

  return (
    <div className="docs-code">
      <div className="docs-code-bar">
        <span className="docs-code-lang">
          {lang ? langLabel(lang) : "text"}
        </span>
        <CopyButton text={code} />
      </div>
      {html ? (
        // biome-ignore lint/security/noDangerouslySetInnerHtml: Shiki HTML from a local highlighter over fenced source text we already own
        <div dangerouslySetInnerHTML={{ __html: html }} />
      ) : (
        <pre>
          <code>{code}</code>
        </pre>
      )}
    </div>
  );
}

function HighlightedPre({ children }: { children?: ReactNode }) {
  const child = Children.toArray(children)[0];
  if (!isValidElement(child)) {
    return <pre>{children}</pre>;
  }
  const props = child.props as { className?: string; children?: ReactNode };
  return (
    <CodeBlock
      lang={fenceLanguage(props.className)}
      code={String(props.children ?? "").replace(/\n$/, "")}
    />
  );
}

function headingId(sectionId: string, children: ReactNode): string {
  const text = headingText(children);
  return text ? `${sectionId}-${slug(text)}` : sectionId;
}

function HeadingAnchor({ id }: { id: string }) {
  return (
    <a
      className="docs-anchor"
      href={`#${id}`}
      aria-label="Link to this heading"
    >
      #
    </a>
  );
}

export function markdownComponents(sectionId: string): Components {
  return {
    h1: ({ children }) => <h1>{children}</h1>,
    h2: ({ children }) => {
      const id = headingId(sectionId, children);
      return (
        <h2 id={id}>
          {children}
          <HeadingAnchor id={id} />
        </h2>
      );
    },
    h3: ({ children }) => {
      const id = headingId(sectionId, children);
      return (
        <h3 id={id}>
          {children}
          <HeadingAnchor id={id} />
        </h3>
      );
    },
    a: ({ href, children }) => (
      <a
        href={href}
        target={href?.startsWith("http") ? "_blank" : undefined}
        rel={href?.startsWith("http") ? "noreferrer" : undefined}
      >
        {children}
      </a>
    ),
    pre: ({ children }) => <HighlightedPre>{children}</HighlightedPre>,
    table: ({ children }) => (
      <div className="docs-table-wrap">
        <table>{children}</table>
      </div>
    ),
  };
}

export const MarkdownSection = memo(function MarkdownSection({
  id,
  title,
  source,
}: {
  id: string;
  title: string;
  source: string;
}) {
  return (
    <section
      className="docs-section"
      id={id}
      data-section={id}
      aria-label={title}
    >
      <Markdown remarkPlugins={[remarkGfm]} components={markdownComponents(id)}>
        {source}
      </Markdown>
    </section>
  );
});
