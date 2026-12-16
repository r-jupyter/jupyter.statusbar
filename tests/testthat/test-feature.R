test_that("the feature declared in DESCRIPTION is the one the code speaks", {
  # jupyter::jupyter_sitrep() and jupyter.pkgdown::extension_card() read
  # these fields: they must name the comm target and protocol of the code.
  desc <- utils::packageDescription("jupyter.statusbar")
  expect_identical(desc[["Config/jupyter/feature"]], "Status bar")
  expect_identical(desc[["Config/jupyter/capability"]], status_target)
  protocols <- trimws(strsplit(desc[["Config/jupyter/protocols"]], ",")[[1]])
  expect_true(as.character(status_protocol_version) %in% protocols)
  expect_match(desc[["Config/jupyter/extension"]], "^jupyterlab-r-")
})
