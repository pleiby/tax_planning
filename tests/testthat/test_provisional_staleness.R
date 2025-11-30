context("Provisional tax table staleness guard")

# Purpose:
# Detect provisional tax table entries whose publication_date is older than a configured
# max age (default 450 days) to prompt refresh with authoritative Rev. Proc.
# Current logic: test passes if no provisional table exceeds threshold.
# This conservative threshold avoids false failures while still catching neglect.
# Adjust max_age_days downward (e.g. 365 or 300) once workflow for annual refresh is stable.

library(testthat)
source(file.path("..", "..", "R", "tax_tables.R"))

is_stale <- function(pub_date, max_age_days) {
  as.numeric(Sys.Date() - pub_date) > max_age_days
}

test_that("No provisional tax tables are stale beyond threshold", {
  max_age_days <- 450
  years <- c(2025, 2026)  # known provisional years
  stale_found <- FALSE
  stale_msgs <- c()
  for (yr in years) {
    md <- tax_table_metadata(yr, use_provisional = TRUE)
    if (md$provisional) {
      age_days <- as.numeric(Sys.Date() - md$publication_date)
      if (is_stale(md$publication_date, max_age_days)) {
        stale_found <- TRUE
        stale_msgs <- c(stale_msgs, sprintf("Year %d provisional table is %d days old (>%d).", yr, age_days, max_age_days))
      }
    }
  }
  expect_false(stale_found, info = paste(stale_msgs, collapse = "\n"))
})
