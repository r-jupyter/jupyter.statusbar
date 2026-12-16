# jupyter.statusbar 0.0.0.9000

* The package declares its feature in its `DESCRIPTION`, with the
  `Config/jupyter/*` fields: `jupyter::jupyter_sitrep()` reports status bar from
  them, and `jupyter.pkgdown::extension_card()` shows them.

* `status_item()` shows an item in the Jupyter status bar, with a handle to
  `$update()` and `$remove()` it, and `local_status_item()` one that is
  removed when the calling function exits.
