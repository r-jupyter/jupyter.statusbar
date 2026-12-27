# jupyter.statusbar (development version)

# jupyter.statusbar 0.1.0

First release: items in the Jupyter status bar from R, for xeus-r 1.0.0 and
hera 1.0.0. It needs R 4.6.0 or later. JupyterLab shows the items with the
[jupyterlab-r-statusbar](https://github.com/r-jupyter/jupyterlab-r-statusbar)
extension; outside a kernel, they are not shown, and code runs the same.

* `status_item()` shows a text in the status bar, on the left or on the right,
  and leaves nothing in the notebook. It returns a handle: `$update()` changes
  the item while the cell is still running, and `$remove()` removes it.

* `local_status_item()` shows an item that is removed when the calling
  function exits, whether it returns, fails or is interrupted.

* `progress` draws a small bar next to the text: a number between 0 and 1, or
  `NA` when it is unknown.

* A page that connects to the kernel later shows the items too.

* The protocol between the kernel and the frontend, version 1, doesn't depend
  on R. It is documented with the extension, in
  [PROTOCOL.md](https://github.com/r-jupyter/jupyterlab-r-statusbar/blob/main/PROTOCOL.md).
