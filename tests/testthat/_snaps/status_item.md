# remove() sends remove, closes the comm, and ends the handle

    Code
      item$update("Again")
    Condition
      Error in `item$update()`:
      ! Status item "sim" was removed.

# status_item() checks its arguments

    Code
      status_item(1)
    Condition
      Error in `status_item()`:
      ! `text` must be a single string, not a number.
    Code
      status_item(c("a", "b"))
    Condition
      Error in `status_item()`:
      ! `text` must be a single string, not a character vector.
    Code
      status_item(NA_character_)
    Condition
      Error in `status_item()`:
      ! `text` must be a single string, not a character `NA`.
    Code
      status_item("a", id = "")
    Condition
      Error in `status_item()`:
      ! `id` must be a single non-empty string, not `""`.
    Code
      status_item("a", align = "middle")
    Condition
      Error in `status_item()`:
      ! `align` must be one of "left" or "right", not "middle".

