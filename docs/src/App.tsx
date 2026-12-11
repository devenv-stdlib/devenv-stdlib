import { useEffect, useMemo, useRef, useState } from "react";
import { BackToTop } from "./BackToTop";
import { MarkdownSection } from "./markdown";
import { groups, sections } from "./sections";
import { SpTheme } from "./spectrum";
import { useActiveSection } from "./useActiveSection";

type Theme = "light" | "dark";

const THEME_KEY = "devenv-stdlib-docs-theme";
const GITHUB_URL = "https://github.com/devenv-stdlib/devenv-stdlib";

function storedTheme(): Theme | null {
  const stored = window.localStorage.getItem(THEME_KEY);
  return stored === "light" || stored === "dark" ? stored : null;
}

function initialTheme(): Theme {
  return (
    storedTheme() ??
    (window.matchMedia("(prefers-color-scheme: dark)").matches
      ? "dark"
      : "light")
  );
}

function scrollToId(id: string, root: HTMLElement | null) {
  const el = document.getElementById(id);
  if (!el) {
    return;
  }
  if (root) {
    const offset =
      el.getBoundingClientRect().top -
      root.getBoundingClientRect().top +
      root.scrollTop;
    root.scrollTo({ top: Math.max(0, offset - 12), behavior: "smooth" });
  } else {
    el.scrollIntoView({ behavior: "smooth", block: "start" });
  }
  history.replaceState(null, "", `#${id}`);
}

export function App() {
  const [scrollerEl, setScrollerEl] = useState<HTMLElement | null>(null);
  const [pending, setPending] = useState<string | null>(null);
  const [theme, setTheme] = useState<Theme>(initialTheme);
  const [query, setQuery] = useState("");
  const [navOpen, setNavOpen] = useState(false);
  const [progress, setProgress] = useState(0);
  const frame = useRef(0);

  const navIds = useMemo(
    () =>
      sections.flatMap((section) => [
        section.id,
        ...section.headings.map((h) => h.id),
      ]),
    [],
  );
  const active = useActiveSection(navIds, scrollerEl);
  const highlight = pending ?? active;

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    if (!q) {
      return sections;
    }
    return sections.filter((section) => {
      const haystack = [
        section.title,
        section.summary,
        ...section.headings.map((h) => h.title),
      ]
        .join(" ")
        .toLowerCase();
      return haystack.includes(q);
    });
  }, [query]);

  useEffect(() => {
    window.localStorage.setItem(THEME_KEY, theme);
    document.documentElement.dataset.theme = theme;
  }, [theme]);

  useEffect(() => {
    const id = window.location.hash.replace(/^#/, "");
    if (id && scrollerEl) {
      setPending(id);
      requestAnimationFrame(() => scrollToId(id, scrollerEl));
    }
  }, [scrollerEl]);

  useEffect(() => {
    if (!pending || !scrollerEl) {
      return;
    }
    const clear = () => setPending(null);
    scrollerEl.addEventListener("scrollend", clear);
    const timeout = window.setTimeout(clear, 800);
    return () => {
      scrollerEl.removeEventListener("scrollend", clear);
      window.clearTimeout(timeout);
    };
  }, [pending, scrollerEl]);

  const goTo = (id: string) => {
    setPending(id);
    setNavOpen(false);
    scrollToId(id, scrollerEl);
  };

  const onScroll = () => {
    if (!scrollerEl) {
      return;
    }
    cancelAnimationFrame(frame.current);
    frame.current = requestAnimationFrame(() => {
      const max = scrollerEl.scrollHeight - scrollerEl.clientHeight;
      setProgress(max > 0 ? scrollerEl.scrollTop / max : 0);
    });
  };

  const toggleTheme = () => {
    setTheme((current) => (current === "dark" ? "light" : "dark"));
  };

  return (
    <SpTheme system="spectrum-two" color={theme} scale="medium">
      <div className="docs-app" data-nav={navOpen ? "open" : "closed"}>
        <header className="docs-header">
          <button
            type="button"
            className="docs-menu"
            aria-expanded={navOpen}
            aria-controls="docs-sidebar"
            onClick={() => setNavOpen((open) => !open)}
          >
            Menu
          </button>
          <a
            className="docs-brand"
            href="#overview"
            onClick={(event) => {
              event.preventDefault();
              goTo("overview");
            }}
          >
            devenv-stdlib
          </a>
          <span className="docs-tagline">Monorepo toolchain docs</span>
          <div className="docs-header-actions">
            <a
              className="docs-header-link"
              href={GITHUB_URL}
              target="_blank"
              rel="noreferrer"
            >
              GitHub
            </a>
            <button
              type="button"
              className="docs-theme"
              aria-label={`Switch to ${theme === "dark" ? "light" : "dark"} theme`}
              onClick={toggleTheme}
            >
              {theme === "dark" ? "Light" : "Dark"}
            </button>
          </div>
          <div className="docs-progress" aria-hidden="true">
            <div
              className="docs-progress-fill"
              style={{ transform: `scaleX(${progress})` }}
            />
          </div>
        </header>
        <aside className="docs-sidebar" id="docs-sidebar" aria-label="Documentation">
          <input
            className="docs-filter"
            type="search"
            value={query}
            placeholder="Filter pages and sections"
            aria-label="Filter pages and sections"
            onChange={(event) => setQuery(event.target.value)}
          />
          <nav className="docs-nav">
            {groups.map((group) => {
              const items = filtered.filter(
                (section) => section.group === group.id,
              );
              if (items.length === 0) {
                return null;
              }
              return (
                <div className="docs-nav-group" key={group.id}>
                  <p className="docs-nav-group-title">{group.title}</p>
                  <ul>
                    {items.map((section) => {
                      const isActive =
                        highlight === section.id ||
                        section.headings.some((h) => h.id === highlight);
                      return (
                        <li key={section.id}>
                          <a
                            className="docs-nav-link"
                            data-active={highlight === section.id}
                            href={`#${section.id}`}
                            onClick={(event) => {
                              event.preventDefault();
                              goTo(section.id);
                            }}
                          >
                            {section.title}
                          </a>
                          {isActive && section.headings.length > 0 ? (
                            <ul className="docs-nav-headings">
                              {section.headings.map((heading) => (
                                <li key={heading.id}>
                                  <a
                                    className="docs-nav-heading"
                                    data-active={highlight === heading.id}
                                    href={`#${heading.id}`}
                                    onClick={(event) => {
                                      event.preventDefault();
                                      goTo(heading.id);
                                    }}
                                  >
                                    {heading.title}
                                  </a>
                                </li>
                              ))}
                            </ul>
                          ) : null}
                        </li>
                      );
                    })}
                  </ul>
                </div>
              );
            })}
            {filtered.length === 0 ? (
              <p className="docs-nav-empty">No page or section matches.</p>
            ) : null}
          </nav>
        </aside>
        <main
          className="docs-main"
          ref={setScrollerEl}
          onScroll={onScroll}
        >
          {sections.map((section, index) => {
            const prev = sections[index - 1];
            const next = sections[index + 1];
            return (
              <div className="docs-page" key={section.id}>
                <MarkdownSection
                  id={section.id}
                  title={section.title}
                  source={section.source}
                />
                {prev || next ? (
                  <nav className="docs-pager" aria-label="Previous and next page">
                    {prev ? (
                      <a
                        className="docs-pager-link"
                        href={`#${prev.id}`}
                        onClick={(event) => {
                          event.preventDefault();
                          goTo(prev.id);
                        }}
                      >
                        <span>Previous</span>
                        {prev.title}
                      </a>
                    ) : (
                      <span />
                    )}
                    {next ? (
                      <a
                        className="docs-pager-link docs-pager-next"
                        href={`#${next.id}`}
                        onClick={(event) => {
                          event.preventDefault();
                          goTo(next.id);
                        }}
                      >
                        <span>Next</span>
                        {next.title}
                      </a>
                    ) : null}
                  </nav>
                ) : null}
              </div>
            );
          })}
          <footer className="docs-footer">
            <p>
              devenv-stdlib · <a href={GITHUB_URL}>source</a> ·{" "}
              <a href="https://devenv.sh/">devenv</a>
            </p>
          </footer>
        </main>
        <BackToTop root={scrollerEl} />
      </div>
    </SpTheme>
  );
}
