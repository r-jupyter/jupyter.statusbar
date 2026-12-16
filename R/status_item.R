#' Show an item in the status bar
#'
#' @description
#' `status_item()` shows a text in the Jupyter frontend's status bar, and
#' returns a handle to change it while it applies:
#'
#' * `$update(text)` changes the item's text. Returns the handle, invisibly.
#' * `$remove()` removes the item. Removing it again does nothing.
#' * `$id` is the item's id, and `$text` its current text.
#'
#' `local_status_item()` shows an item that is removed when the calling
#' function exits, whether it returns, fails or is interrupted.
#'
#' Unlike a notification, an item shows a state: it stays until it is
#' removed, it belongs to the kernel that created it, and the frontend
#' removes it when the kernel restarts or shuts down. In JupyterLab, with
#' the [jupyterlab-r-statusbar](https://github.com/r-jupyter/jupyterlab-r-statusbar)
#' extension, items show while a notebook or console on their kernel is the
#' current one. Updates show while the cell is still running: R never waits
#' for the frontend.
#'
#' @details
#' In a xeus-r kernel, an item is a comm to the frontend, as described in
#' the [protocol](https://github.com/r-jupyter/jupyterlab-r-statusbar/blob/main/PROTOCOL.md),
#' which any kernel can speak. A frontend without the extension doesn't show
#' items, and R can't tell.
#'
#' A page that connects to the kernel later shows the items already shown
#' if its frontend says it supports them, as JupyterLab does with the
#' [jupyterlab-frontend-capabilities](https://github.com/r-jupyter/jupyterlab-frontend-capabilities)
#' plugin: R sends them again. Without it, it shows only the items created
#' after it connected.
#'
#' Creating an item with the `id` of one that is still shown replaces it, so
#' that a cell that creates an item can run again. The handle of the
#' replaced item is removed.
#'
#' Elsewhere, as in a terminal or a kernel without comms, items are not
#' shown, and the handle only keeps track of the text.
#'
#' @param text The item's text, a single string. Plain text: Markdown and
#'   HTML are shown as they are. Frontends may shorten long texts.
#' @param id The item's id, a single string, unique among the items of the
#'   R session. By default, a new id.
#' @param align Where the item goes in the status bar: `"left"` or
#'   `"right"`.
#' @param .local_envir The environment whose end removes the item.
#'
#' @returns A handle to the item, an object of class `jupyter_status_item`.
#'
#' @examples
#' item <- status_item("Preparing simulation", align = "right")
#' for (i in 1:4) {
#'   Sys.sleep(0.1)
#'   item$update(sprintf("Simulating: %d%%", i * 25))
#' }
#' item$remove()
#'
#' simulate <- function() {
#'   item <- local_status_item("Simulating")
#'   Sys.sleep(0.1)
#'   "done"
#' }
#' simulate()
#'
#' @export
status_item <- function(text, id = NULL, align = c("left", "right")) {
  text <- check_text(text)
  id <- if (is.null(id)) status_item_id() else check_id(id)
  align <- check_align(align)
  StatusItem$new(id, text, align)
}

#' @rdname status_item
#' @export
local_status_item <- function(
  text,
  id = NULL,
  align = c("left", "right"),
  .local_envir = parent.frame()
) {
  # An interrupt between showing the item and planning its removal would
  # leave it shown.
  suspendInterrupts({
    item <- status_item(text, id = id, align = align)
    withr::defer(item$remove(), envir = .local_envir)
  })
  item
}

# The comm target and the version of the protocol, PROTOCOL.md of
# jupyterlab-r-statusbar.
status_target <- "r-jupyter.statusbar"
status_protocol_version <- 1L

StatusItem <- R6::R6Class(
  "jupyter_status_item",
  public = list(
    initialize = function(id, text, align) {
      private$.id <- id
      private$.text <- text
      private$align <- align
      # An item with the same id is replaced: PROTOCOL.md, "Ids".
      previous <- the$items[[id]]
      if (!is.null(previous)) {
        previous$remove()
      }
      # Interrupts would leave an open comm without its handle.
      suspendInterrupts({
        private$comm <- status_open(id, text, align)
        # Only items that are shown can be replaced: the others need no
        # keeping.
        if (!is.null(private$comm)) {
          the$items[[id]] <- self
        }
      })
    },

    update = function(text) {
      private$check_active()
      text <- check_text(text)
      if (!identical(text, private$.text)) {
        if (!is.null(private$comm)) {
          private$comm$send(data = list(method = "update", text = text))
        }
        # Only once sent: an update that fails can be tried again.
        private$.text <- text
      }
      invisible(self)
    },

    remove = function() {
      if (private$removed) {
        return(invisible(self))
      }
      if (!is.null(private$comm)) {
        # Both: a frontend removes the item on either, PROTOCOL.md. The
        # comm is closed even if the message fails, and the item is only
        # removed once it is: a removal that fails can be tried again.
        comm <- private$comm
        suspendInterrupts(
          tryCatch(
            comm$send(data = list(method = "remove")),
            finally = {
              comm$close()
              private$comm <- NULL
            }
          )
        )
      }
      private$removed <- TRUE
      if (identical(the$items[[private$.id]], self)) {
        the$items[[private$.id]] <- NULL
      }
      invisible(self)
    },

    print = function(...) {
      state <- if (private$removed) "removed" else "shown"
      cat(sprintf(
        "<jupyter_status_item %s, %s>: %s\n",
        private$.id,
        state,
        private$.text
      ))
      invisible(self)
    }
  ),

  active = list(
    id = function() private$.id,
    text = function() private$.text
  ),

  private = list(
    .id = NULL,
    .text = NULL,
    align = NULL,
    comm = NULL,
    removed = FALSE,

    # Sends the item again, for frontends that connected since it was
    # created: on a new comm, which replaces it in the frontends that show
    # it (PROTOCOL.md, "Ids"), before the old one is closed.
    reopen = function() {
      suspendInterrupts({
        comm <- status_open(private$.id, private$.text, private$align)
        if (!is.null(comm)) {
          previous <- private$comm
          private$comm <- comm
          previous$close()
        }
      })
      invisible(self)
    },

    check_active = function(call = rlang::caller_env()) {
      if (private$removed) {
        cli::cli_abort(
          "Status item {.val {private$.id}} was removed.",
          call = call
        )
      }
    }
  )
)

# Opens the comm of a new item, and returns it, or NULL without comms.
status_open <- function(id, text, align) {
  if (!hera::xeusr_has_capability("comm")) {
    return(NULL)
  }
  comm <- hera::comm_new(status_target, description = "status item")
  comm$open(
    data = list(
      version = status_protocol_version,
      id = id,
      text = text,
      align = align
    )
  )
  comm
}

# Returns the text as a plain string: a class such as AsIs, from I(), would
# make it a JSON array.
check_text <- function(text, call = rlang::caller_env()) {
  if (!rlang::is_string(text)) {
    cli::cli_abort(
      "{.arg text} must be a single string, not {.obj_type_friendly {text}}.",
      call = call
    )
  }
  as.character(text)
}

check_id <- function(id, call = rlang::caller_env()) {
  if (!rlang::is_string(id) || !nzchar(id)) {
    cli::cli_abort(
      "{.arg id} must be a single non-empty string, not {.obj_type_friendly {id}}.",
      call = call
    )
  }
  as.character(id)
}

check_align <- function(align, call = rlang::caller_env()) {
  rlang::arg_match(align, c("left", "right"), error_call = call)
}
