# Item ids, PROTOCOL.md of jupyterlab-r-statusbar: unique among the items of
# the R session. R generates them so that it never waits for the frontend.
#
# The token is made by tempfile(), which doesn't use R's random number
# generator: creating an item never changes .Random.seed.

the <- new.env(parent = emptyenv())
the$count <- 0L
# The items shown, by id.
the$items <- list()

status_item_id <- function() {
  if (is.null(the$token)) {
    the$token <- basename(tempfile(""))
  }
  the$count <- the$count + 1L
  paste0(the$token, "-", the$count)
}
