# A frontend that connects to the kernel after items were created hasn't
# seen them. When one says that it shows status items, through the
# jupyterlab-frontend-capabilities protocol, the items shown are sent again.
#
# The handler is registered when the package is loaded. Outside a kernel, or
# in a kernel that can't tell what its frontends support, hera makes it a
# no-op.

.onLoad <- function(libname, pkgname) {
  status_replay_start()
}

.onUnload <- function(libpath) {
  status_replay_stop()
}

status_replay_start <- function() {
  status_replay_stop()
  the$stop_replay <- hera::frontend_on_announce(status_replay)
  invisible()
}

status_replay_stop <- function() {
  if (!is.null(the$stop_replay)) {
    the$stop_replay()
    the$stop_replay <- NULL
  }
  invisible()
}

# Called with what a frontend announces, each time it does.
status_replay <- function(capabilities, connection) {
  capability <- capabilities[[status_target]]
  if (!status_protocol_version %in% unlist(capability$protocols)) {
    return(invisible())
  }
  for (item in the$items) {
    item$.__enclos_env__$private$reopen()
  }
  invisible()
}
