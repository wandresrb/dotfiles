-- cssls override on top of the config shipped by nvim-lspconfig.
--
-- Tailwind v4 is configured FROM CSS (`@theme`, `@utility`, `@plugin`,
-- `@custom-variant`, `@source`), and vscode-css-language-server does not know those
-- at-rules: it flags every one as «Unknown at rule». That was 16 false warnings in
-- a single file of the nvim-dios project.
--
-- No validation is lost: the one that does understand those directives is
-- tailwindcss-language-server, which attaches to the same buffer and brings its own
-- lint (`invalidTailwindDirective`).
return {
  settings = {
    css = { lint = { unknownAtRules = 'ignore' } },
    scss = { lint = { unknownAtRules = 'ignore' } },
    less = { lint = { unknownAtRules = 'ignore' } },
  },
}
