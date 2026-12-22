# AGENTS.md

Instructions for coding agents and contributors.

## What this is

The R package `jupyter.statusbar`: items in the Jupyter status bar from R,
through the [xeus-r](https://github.com/jupyter-xeus/xeus-r) kernel. The
JupyterLab extension
[jupyterlab-r-statusbar](https://github.com/r-jupyter/jupyterlab-r-statusbar)
shows them.

- `R/status_item.R`: `status_item()`, `local_status_item()`, and the handle,
  an R6 class holding the item's comm.
- `R/id.R`: item ids, and the items shown, by id.

## Build and check

```r
devtools::document()
devtools::test()
devtools::check()
```

Format with [Air](https://posit-dev.github.io/air/) (`air format .`); CI
checks it.

## Invariants

- The protocol is documented with the extension, in its
  [PROTOCOL.md](https://github.com/r-jupyter/jupyterlab-r-statusbar/blob/main/PROTOCOL.md),
  because it doesn't depend on R: other kernels speak it too. This package
  implements it (`status_protocol_version`). A change that an older side would
  misunderstand gets a new version, and PROTOCOL.md changes first.
- The API doesn't depend on JupyterLab: no JupyterLab names or options in
  R's arguments.
- The package uses the kernel only through
  [hera](https://github.com/r-jupyter/hera)'s exported functions. Tests use
  `hera::local_mock_kernel()`.
- An item never writes to the cell's output, and R never waits for the
  frontend.
- Creating an item doesn't change R's random number generator state.
- It must load and work outside a kernel, where items aren't shown.
- `R (>= 4.6.0)` in DESCRIPTION and the oldest R in
  `.github/workflows/R-CMD-check.yaml` change together.

## The website

https://r-jupyter.github.io/jupyter.statusbar/, built by pkgdown with the r-jupyter
template, [jupyter.pkgdown](https://github.com/r-jupyter/jupyter.pkgdown),
and published by the pkgdown workflow from main. `_pkgdown.yml` holds only
what is this package's own: its URL, reference sections and articles. The article `vignettes/articles/extension.Rmd` explains how the package relates to its JupyterLab extension, with `jupyter.pkgdown::extension_card()`; it is on the site, not in the package.

The figures of `vignettes/articles/progress.Rmd`, in light and dark, are
taken by the preview, which has the packages and extensions together, in a
checkout of [preview](https://github.com/r-jupyter/preview):
`MEDIA_DIR=<folder> pixi run -e additional media` writes them to
`<folder>/jupyter.statusbar/`. The code of the cells is in its
`ui-tests/tests/articles.spec.ts`: change it with the article's.
