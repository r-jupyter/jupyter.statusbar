#' Show an item in the status bar
#'
#' @description
#' `status_item()` shows a text in the Jupyter frontend's status bar, and
#' returns a handle to change it while it applies:
#'
#' * `$update(text = NULL, progress = NULL)` changes the item's text, its
#'   progress, or both. Arguments left `NULL` are unchanged. Returns the
#'   handle, invisibly.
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
#' A frontend without the extension closes the item's comm: `$update()` and
#' `$remove()` then do nothing, and never stop the code that calls them.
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
#' @param progress The progress of what the item shows, drawn as a small bar
#'   next to the text: a number between 0 and 1, `NA` when it is unknown, or
#'   `NULL` for no bar.
#' @param .local_envir The environment whose end removes the item.
#'
#' @returns A handle to the item, an object of class `jupyter_status_item`.
#'
#' @examples
#' item <- status_item("Preparing simulation", align = "right", progress = NA)
#' for (i in 1:4) {
#'   Sys.sleep(0.1)
#'   item$update(sprintf("Simulating: %d%%", i * 25), progress = i / 4)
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
status_item <- function(
  text,
  id = NULL,
  align = c("left", "right"),
  progress = NULL
) {
  text <- check_text(text)
  id <- if (is.null(id)) status_item_id() else check_id(id)
  align <- check_align(align)
  progress <- check_progress(progress)
  StatusItem$new(id, text, align, progress)
}

#' @rdname status_item
#' @export
local_status_item <- function(
  text,
  id = NULL,
  align = c("left", "right"),
  progress = NULL,
  .local_envir = parent.frame()
) {
  # An interrupt between showing the item and planning its removal would
  # leave it shown.
  suspendInterrupts({
    item <- status_item(text, id = id, align = align, progress = progress)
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
    initialize = function(id, text, align, progress = NULL) {
      private$.id <- id
      private$.text <- text
      private$align <- align
      private$progress <- progress
      # An item with the same id is replaced: PROTOCOL.md, "Ids".
      previous <- the$items[[id]]
      if (!is.null(previous)) {
        previous$remove()
      }
      # Interrupts would leave an open comm without its handle.
      suspendInterrupts({
        private$comm <- status_open(id, text, align, progress)
        # Only items that are shown can be replaced: the others need no
        # keeping.
        if (!is.null(private$comm)) {
          the$items[[id]] <- self
        }
      })
    },

    update = function(text = NULL, progress = NULL) {
      private$check_active()
      text <- if (is.null(text)) private$.text else check_text(text)
      progress <- check_progress(progress) %||% private$progress
      changed <- c(
        if (!identical(text, private$.text)) list(text = text),
        if (!identical(progress, private$progress)) progress_field(progress)
      )
      if (length(changed)) {
        if (!is.null(private$comm)) {
          comm_try(private$comm$send(
            data = c(list(method = "update"), changed)
          ))
        }
        # Only once sent: an update that fails can be tried again.
        private$.text <- text
        private$progress <- progress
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
            comm_try(comm$send(data = list(method = "remove"))),
            finally = {
              comm_try(comm$close())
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
    progress = NULL,
    comm = NULL,
    removed = FALSE,

    # Sends the item again, for frontends that connected since it was
    # created: on a new comm, which replaces it in the frontends that show
    # it (PROTOCOL.md, "Ids"), before the old one is closed.
    reopen = function() {
      suspendInterrupts({
        comm <- status_open(
          private$.id,
          private$.text,
          private$align,
          private$progress
        )
        if (!is.null(comm)) {
          previous <- private$comm
          private$comm <- comm
          comm_try(previous$close())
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
status_open <- function(id, text, align, progress = NULL) {
  if (!hera::xeusr_has_capability("comm")) {
    return(NULL)
  }
  comm <- hera::comm_new(status_target, description = "status item")
  comm$open(
    data = c(
      list(
        version = status_protocol_version,
        id = id,
        text = text,
        align = align
      ),
      progress_field(progress)
    )
  )
  comm
}

# The progress as the protocol has it: `null` when it is unknown, and absent
# without a bar.
progress_field <- function(progress) {
  if (is.null(progress)) {
    list()
  } else {
    list(progress = if (!is.na(progress)) progress)
  }
}

# Uses a comm that a frontend may have closed, as one without the extension
# does: PROTOCOL.md, "Lifecycle". There is no one to tell then.
comm_try <- function(expr) {
  tryCatch(expr, xeusr_comm_closed = function(error) NULL)
  invisible()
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

# Returns the progress as a plain double, NA when unknown, or NULL.
check_progress <- function(progress, call = rlang::caller_env()) {
  if (is.null(progress)) {
    return(NULL)
  }
  unknown <- length(progress) == 1 && is.atomic(progress) && is.na(progress)
  if (
    !unknown &&
      !(is.numeric(progress) &&
        length(progress) == 1 &&
        progress >= 0 &&
        progress <= 1)
  ) {
    cli::cli_abort(
      "{.arg progress} must be a number between 0 and 1, {.code NA} or {.code NULL}.",
      call = call
    )
  }
  if (unknown) NA_real_ else as.double(progress)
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
