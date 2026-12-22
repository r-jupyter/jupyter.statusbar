item_messages <- function(kernel, item) {
  comm <- Filter(
    function(comm) kernel$sent(comm)[[1]]$data$id == item$id,
    kernel$comms("r-jupyter.statusbar")
  )
  kernel$sent(comm[[length(comm)]])
}

message_types <- function(sent) {
  vapply(sent, function(message) message$type, character(1))
}

test_that("status_item() opens a comm with the item", {
  kernel <- hera::local_mock_kernel()

  item <- status_item("Preparing", id = "sim", align = "right")

  sent <- item_messages(kernel, item)
  expect_equal(message_types(sent), "open")
  expect_equal(
    sent[[1]]$data,
    list(version = 1L, id = "sim", text = "Preparing", align = "right")
  )
  expect_length(kernel$outputs(), 0)
  item$remove()
})

test_that("items are on the left by default, with an id of their own", {
  kernel <- hera::local_mock_kernel()

  a <- status_item("a")
  b <- status_item("b")

  expect_equal(item_messages(kernel, a)[[1]]$data$align, "left")
  expect_match(a$id, "^[0-9a-f]+-[0-9]+$")
  expect_false(a$id == b$id)
  a$remove()
  b$remove()
})

test_that("update() sends the new text, and nothing when it is unchanged", {
  kernel <- hera::local_mock_kernel()

  item <- status_item("Starting")
  expect_invisible(item$update("Computing: 42%"))
  item$update("Computing: 42%")

  sent <- item_messages(kernel, item)
  expect_equal(message_types(sent), c("open", "send"))
  expect_equal(sent[[2]]$data, list(method = "update", text = "Computing: 42%"))
  expect_equal(item$text, "Computing: 42%")
  item$remove()
})

test_that("remove() sends remove, closes the comm, and ends the handle", {
  kernel <- hera::local_mock_kernel()

  item <- status_item("Starting", id = "sim")
  expect_invisible(item$remove())
  item$remove()

  sent <- item_messages(kernel, item)
  expect_equal(message_types(sent), c("open", "send", "close"))
  expect_equal(sent[[2]]$data, list(method = "remove"))
  expect_snapshot(error = TRUE, item$update("Again"))
})

test_that("an item with the id of a shown item replaces it", {
  kernel <- hera::local_mock_kernel()

  first <- status_item("first", id = "sim")
  second <- status_item("second", id = "sim")

  comms <- kernel$comms("r-jupyter.statusbar")
  expect_length(comms, 2)
  expect_equal(
    message_types(kernel$sent(comms[[1]])),
    c("open", "send", "close")
  )
  expect_equal(message_types(kernel$sent(comms[[2]])), "open")
  expect_error(first$update("stale"), class = "rlang_error")

  # Removing the replaced handle leaves the new item alone.
  first$remove()
  expect_equal(message_types(kernel$sent(comms[[2]])), "open")
  second$remove()
})

test_that("local_status_item() removes the item when the function exits", {
  kernel <- hera::local_mock_kernel()

  f <- function(fail = FALSE) {
    item <- local_status_item("Working")
    if (fail) {
      stop("failed")
    }
    item
  }
  item <- f()
  expect_equal(
    message_types(item_messages(kernel, item)),
    c("open", "send", "close")
  )

  expect_error(f(fail = TRUE), "failed")
  comms <- kernel$comms("r-jupyter.statusbar")
  expect_equal(
    message_types(kernel$sent(comms[[length(comms)]])),
    c("open", "send", "close")
  )
})

test_that("status_item() checks its arguments", {
  hera::local_mock_kernel()

  expect_snapshot(error = TRUE, {
    status_item(1)
    status_item(c("a", "b"))
    status_item(NA_character_)
    status_item("a", id = "")
    status_item("a", align = "middle")
  })
})

test_that("items send plain strings", {
  kernel <- hera::local_mock_kernel()

  item <- status_item(I("Starting"), id = I("sim"))
  item$update(I("Done"))

  sent <- item_messages(kernel, item)
  expect_identical(sent[[1]]$data$text, "Starting")
  expect_identical(sent[[1]]$data$id, "sim")
  expect_identical(sent[[2]]$data$text, "Done")
  item$remove()
})

test_that("without comms, items keep their text and send nothing", {
  hera::local_mock_kernel(capabilities = character())

  expect_silent({
    item <- status_item("Starting")
    item$update("Done")
    item$remove()
  })
  expect_equal(item$text, "Done")
})

test_that("creating items doesn't change the random number generator", {
  hera::local_mock_kernel()
  set.seed(1)
  seed <- .Random.seed

  status_item("Starting")$remove()

  expect_identical(.Random.seed, seed)
})

test_that("handles print their id, state and text", {
  hera::local_mock_kernel()
  item <- status_item("Starting", id = "sim")

  expect_output(
    print(item),
    "<jupyter_status_item sim, shown>: Starting",
    fixed = TRUE
  )
  item$remove()
  expect_output(print(item), "removed>", fixed = TRUE)
})

# A comm whose messages fail as long as `fail` is TRUE, and that records
# what it is asked.
failing_comm <- function(item, fail = list(send = TRUE, close = FALSE)) {
  calls <- character()
  comm <- list(
    send = function(data) {
      calls <<- c(calls, paste("send", data$method))
      if (fail$send) stop("Connection lost.")
    },
    close = function() {
      calls <<- c(calls, "close")
      if (fail$close) stop("Connection lost.")
    }
  )
  item$.__enclos_env__$private$comm <- comm
  list(
    calls = function() calls,
    fail = function(send = FALSE, close = FALSE) {
      fail <<- list(send = send, close = close)
    }
  )
}

test_that("an update that fails can be tried again", {
  kernel <- hera::local_mock_kernel()
  item <- status_item("Starting")
  comm <- failing_comm(item)

  expect_error(item$update("Computing"), "Connection lost")
  expect_equal(item$text, "Starting")

  comm$fail()
  item$update("Computing")
  expect_equal(item$text, "Computing")
  expect_equal(comm$calls(), c("send update", "send update"))
  item$remove()
})

test_that("a removal that fails still closes the comm, and can be tried again", {
  kernel <- hera::local_mock_kernel()
  item <- status_item("Starting", id = "retry")
  comm <- failing_comm(item)

  expect_error(item$remove(), "Connection lost")
  expect_equal(comm$calls(), c("send remove", "close"))
  # The frontend removes the item on the close: the retry only ends the
  # handle.
  item$remove()
  expect_equal(comm$calls(), c("send remove", "close"))
  expect_error(item$update("again"), "was removed")
  expect_null(jupyter.statusbar:::the$items[["retry"]])
})

test_that("a removal whose close fails is tried again in full", {
  kernel <- hera::local_mock_kernel()
  item <- status_item("Starting", id = "retry")
  comm <- failing_comm(item, fail = list(send = FALSE, close = TRUE))

  expect_error(item$remove(), "Connection lost")
  expect_identical(jupyter.statusbar:::the$items[["retry"]], item)

  comm$fail()
  item$remove()
  expect_equal(
    comm$calls(),
    c("send remove", "close", "send remove", "close")
  )
  expect_null(jupyter.statusbar:::the$items[["retry"]])
})

test_that("items without comms are not kept", {
  hera::local_mock_kernel(capabilities = character())
  item <- status_item("Starting", id = "kept")
  expect_null(jupyter.statusbar:::the$items[["kept"]])
})

# Registers the replay in the mock kernel, as loading the package does in a
# kernel.
local_replay <- function(.local_envir = parent.frame()) {
  status_replay_start()
  withr::defer(status_replay_stop(), envir = .local_envir)
}

statusbar_frontend <- function(protocols = list(1L)) {
  list("r-jupyter.statusbar" = list(protocols = protocols))
}

test_that("a frontend that announces status items gets the items shown", {
  kernel <- hera::local_mock_kernel()
  local_replay()

  item <- status_item("Starting", id = "sim", align = "right")
  item$update("Computing")
  removed <- status_item("Gone")
  removed$remove()
  first <- kernel$comms("r-jupyter.statusbar")

  kernel$frontend_announce(statusbar_frontend(), connection = "late")

  comms <- kernel$comms("r-jupyter.statusbar")
  expect_length(comms, length(first) + 1)
  sent <- kernel$sent(comms[[length(comms)]])
  expect_equal(
    sent[[1]]$data,
    list(version = 1L, id = "sim", text = "Computing", align = "right")
  )
  # The old comm is closed, without removing the item, which the new one
  # replaced.
  old <- kernel$sent(first[[1]])
  expect_equal(message_types(old), c("open", "send", "close"))

  # The handle goes on with the new comm.
  item$update("Done")
  item$remove()
  expect_equal(
    message_types(kernel$sent(comms[[length(comms)]])),
    c("open", "send", "send", "close")
  )
})

test_that("frontends without status items, or another version, get nothing", {
  kernel <- hera::local_mock_kernel()
  local_replay()
  item <- status_item("Starting")

  kernel$frontend_announce(list(), connection = "none")
  kernel$frontend_announce(statusbar_frontend(list(2L)), connection = "v2")
  expect_length(kernel$comms("r-jupyter.statusbar"), 1)
  item$remove()
})

test_that("an item has a progress, which update() changes", {
  kernel <- hera::local_mock_kernel()

  item <- status_item("Fitting", progress = NA)
  item$update(progress = 0.5)
  item$update(progress = 0.5)
  item$update("Fitting: 75%", progress = 0.75)
  item$update("Fitting: 80%")

  sent <- lapply(item_messages(kernel, item), function(m) m$data)
  expect_length(sent, 4)
  expect_true("progress" %in% names(sent[[1]]))
  expect_null(sent[[1]]$progress)
  expect_equal(sent[[2]], list(method = "update", progress = 0.5))
  expect_equal(
    sent[[3]],
    list(method = "update", text = "Fitting: 75%", progress = 0.75)
  )
  expect_equal(sent[[4]], list(method = "update", text = "Fitting: 80%"))

  # A page that connects later gets the progress too.
  item$.__enclos_env__$private$reopen()
  expect_equal(item_messages(kernel, item)[[1]]$data$progress, 0.75)
  item$remove()

  for (bad in list(2, -1, "a", c(0.1, 0.2), TRUE)) {
    expect_error(status_item("a", progress = bad), "between 0 and 1")
  }
})

test_that("a frontend that closes the comm doesn't stop the code", {
  kernel <- hera::local_mock_kernel()

  item <- status_item("Fitting")
  comms <- kernel$comms("r-jupyter.statusbar")
  kernel$frontend_close(comms[[length(comms)]])

  expect_no_error(item$update("Still fitting"))
  expect_no_error(item$remove())
})
