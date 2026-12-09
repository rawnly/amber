/**
 * A site path with the deploy base in front. The site is served from
 * https://rawnly.github.io/amber/, so a bare "/docs" would leave the project.
 * Every internal link and public asset goes through here.
 */
const base = import.meta.env.BASE_URL.replace(/\/$/, "");

export const url = (path: string) => `${base}${path.startsWith("/") ? path : `/${path}`}`;

/** The current path without the base, for "is this the current page" checks. */
export const withoutBase = (pathname: string) =>
  (pathname.startsWith(base) ? pathname.slice(base.length) : pathname).replace(/\/$/, "") || "/";
