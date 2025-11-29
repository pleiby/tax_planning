# Minimal testthat runner for a plain R project
if (!requireNamespace("testthat", quietly = TRUE)) {
  install.packages("testthat")
}

# Ensure core code is available
source(file.path("R", "tax_tables.R"))

# Source the Rmd-defined functions by evaluating chunks indirectly is complex.
# Instead, for now, we expect the knit to have defined functions in the session.
# For direct test runs, re-source a small helper that defines needed functions,
# or require the user to run tests after knitting. Here we borrow key functions
# directly from the Rmd via sourcing the file and letting R evaluate.

# Caution: sourcing an Rmd will execute chunks. Prefer a lightweight shim.
# We'll run tests that only depend on `tax_tables.R` plus a small inline helper.

# Run all tests under tests/testthat
if (dir.exists("tests/testthat")) {
  testthat::test_dir("tests/testthat", reporter = "summary")
}
