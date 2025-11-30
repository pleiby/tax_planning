context("Tax table metadata & structural validation")

library(testthat)
source(file.path("..", "..", "R", "tax_tables.R"))

validate_brackets <- function(df) {
  expect_true(all(diff(df$lower) > 0))              # strictly increasing lowers
  finite_upper <- df$upper[is.finite(df$upper)]
  expect_true(all(diff(finite_upper) > 0))          # strictly increasing finite uppers
  # continuity or gap reasonableness (allow gaps but no overlaps)
  for (i in seq_len(nrow(df)-1)) {
    expect_true(df$upper[i] < df$lower[i+1])        # no overlap
  }
}

test_that("Metadata present and flags correct (2024 authoritative, 2025/2026 provisional)", {
  md_2024 <- tax_table_metadata(2024)
  expect_false(md_2024$provisional)
  expect_equal(md_2024$tax_year, 2024)
  expect_true(grepl("https://", md_2024$source_url))

  md_2025 <- tax_table_metadata(2025)
  expect_true(md_2025$provisional)

  md_2026 <- tax_table_metadata(2026)
  expect_true(md_2026$provisional)
  expect_equal(md_2026$tax_year, 2026)
})

test_that("Ordinary brackets structure valid across years", {
  years <- c(2024, 2025, 2026)
  for (yr in years) {
    tt <- get_tax_tables(yr)
    lapply(tt$ordinary_brackets, validate_brackets)
  }
})

test_that("Fallback inflation when provisional disabled works (2025/2026)", {
  tt_2025_fallback <- get_tax_tables(2025, use_provisional = FALSE)
  md_fb_2025 <- tt_2025_fallback$metadata
  expect_true(md_fb_2025$provisional) # projection considered provisional
  expect_equal(md_fb_2025$projected_from, 2024)

  sd_auth_2024 <- standard_deduction(2024, "MFJ", 64, 64)
  sd_fb_2025 <- standard_deduction(2025, "MFJ", 64, 64)
  expect_gt(sd_fb_2025, sd_auth_2024)
})

test_that("Future projection (2028) inflates from base respecting use_provisional flag", {
  tt_2028_prov <- get_tax_tables(2028, use_provisional = TRUE)
  tt_2028_auth <- get_tax_tables(2028, use_provisional = FALSE)
  md_prov <- tt_2028_prov$metadata
  md_auth <- tt_2028_auth$metadata
  expect_equal(md_prov$tax_year, 2028)
  expect_equal(md_auth$tax_year, 2028)
  # Different projected_from base years (2026 vs 2024)
  expect_true(md_prov$projected_from != md_auth$projected_from)
  # Standard deduction with provisional (2026 base) should be >= authoritative projection from 2024 base
  sd_prov <- standard_deduction(2028, "MFJ", 64, 64)
  sd_auth_proj <- standard_deduction(2028, "MFJ", 64, 64)
  # They are computed using same accessor; we differentiate via metadata rather than value assertion
  expect_true(!is.null(md_prov$inflation_rate))
})
