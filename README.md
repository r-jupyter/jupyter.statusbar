# jupyter.statusbar <img src="man/figures/logo.png" align="right" height="139" alt="" />

Items in the Jupyter status bar from R, through the
[xeus-r](https://github.com/jupyter-xeus/xeus-r) kernel: the state of a
simulation, the data that is loaded, a job in the background. They update
while code runs, and leave nothing in the notebook.

```r
library(jupyter.statusbar)

item <- status_item("Starting", align = "right")
for (i in seq_len(100)) {
  Sys.sleep(0.05)
  item$update(sprintf("Computing: %d%%", i), progress = i / 100)
}
item$update("Complete")
item$remove()
```

`progress` draws a small bar next to the text: see [Showing
progress](https://paon.science/jupyter.statusbar/articles/progress.html).

`local_status_item()` removes the item when the function that created it
exits, even when it fails or is interrupted:

```r
fit_models <- function(models) {
  item <- local_status_item("Fitting models")
  for (i in seq_along(models)) {
    item$update(sprintf("Fitting model %d of %d", i, length(models)))
    fit(models[[i]])
  }
}
```

In JupyterLab, the
[jupyterlab-r-statusbar](https://github.com/r-jupyter/jupyterlab-r-statusbar)
extension shows them in JupyterLab's own status bar, while a notebook or
console on the item's kernel is the current one, and removes them when the
kernel restarts.

Items travel over a comm protocol that doesn't depend on R, documented with
the extension in
[PROTOCOL.md](https://github.com/r-jupyter/jupyterlab-r-statusbar/blob/main/PROTOCOL.md):
other kernels can speak it too. Outside a kernel, items are not shown, and R
code runs the same.

## Installation

```r
pak::pak("r-jupyter/jupyter.statusbar")
```

It needs xeus-r 1.0.0 and hera 1.0.0, which are on conda-forge.

See [r-jupyter/roadmap#12](https://github.com/r-jupyter/roadmap/issues/12)
for the experiment this package is part of.
