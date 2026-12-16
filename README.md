# jupyter.statusbar

Items in the Jupyter status bar from R, through the
[xeus-r](https://github.com/jupyter-xeus/xeus-r) kernel.

```r
item <- jupyter.statusbar::status_item("Starting")
item$update("Computing: 42%")
item$remove()
```

In JupyterLab, the
[jupyterlab-r-statusbar](https://github.com/r-jupyter/jupyterlab-r-statusbar)
extension shows them in JupyterLab's own status bar.

Work in progress: see [r-jupyter/roadmap#12](https://github.com/r-jupyter/roadmap/issues/12).
