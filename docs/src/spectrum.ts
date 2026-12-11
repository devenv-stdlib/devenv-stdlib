import { createComponent } from "@lit/react";
import { Theme } from "@spectrum-web-components/theme";
import "@spectrum-web-components/theme/sp-theme.js";
import "@spectrum-web-components/theme/src/spectrum-two/themes.js";
import type { ReactElement, ReactNode } from "react";
import React from "react";

type Wc<P> = (props: P & { children?: ReactNode }) => ReactElement | null;

function asWc<P>(component: object): Wc<P> {
  return component as unknown as Wc<P>;
}

export const SpTheme = asWc<{
  system?: string;
  color?: string;
  scale?: string;
}>(
  createComponent({
    react: React,
    tagName: "sp-theme",
    elementClass: Theme,
  }),
);
