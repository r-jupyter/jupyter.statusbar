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
