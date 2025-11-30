context("Cross-year inflation sanity tests")

# These tests assert that projected future-year tax tables produced by get_tax_tables()
# follow the uniform inflation logic declared in metadata, and that disabling provisional
# tables causes fallback projection from the latest authoritative year (2024) rather than the
# provisional 2026 baseline.
#
# Expectations / Assumptions:
# 1. For years > 2026 with use_provisional = TRUE, projection base year = 2026 (provisional).
# 2. For years > 2026 with use_provisional = FALSE, projection base year = 2024 (authoritative).
# 3. Inflation is applied uniformly to bracket lower/upper boundaries and standard deduction
#    (excluding NIIT thresholds which are statutory flat).
# 4. Rounding is to nearest whole dollar; allow ±1 difference due to rounding.
# 5. Long-term capital gain brackets for 2026 provisional are placeholders; we only sanity-check
#    standard deduction and ordinary bracket scaling here.
# 6. Metadata must include: projected_from, inflation_rate, tax_year, provisional flag.
#
# If underlying logic changes (e.g., bracket-specific inflation factors or legislative
# adjustments), update these tests to reflect the new projection method.

library(testthat)
source(file.path("..", "..", "R", "tax_tables.R"))

# Helper: compute expected inflated value
inflated_value <- function(base, rate, years_forward) round(base * (1 + rate) ^ years_forward)

# Helper: assert near with tolerance 1 dollar
expect_near_dollar <- function(observed, expected) {
  diff <- abs(observed - expected)
  expect_true(diff <= 1, info = paste("Observed", observed, "Expected", expected, "Diff", diff))
}

test_that("Projected future years (use_provisional=TRUE) inflate from 2026 base", {
  base_2026 <- get_tax_tables(2026, use_provisional = TRUE)
  infl_rate <- 0.028  # default_inflation_rate
  years_check <- c(2027, 2028)
  for (yr in years_check) {
    tt <- get_tax_tables(yr, use_provisional = TRUE)
    md <- tt$metadata
    expect_equal(md$projected_from, 2026)
    expect_true(md$provisional)
    years_forward <- yr - 2026
    # Standard deduction MFJ
    exp_sd_mfj <- inflated_value(base_2026$standard_deduction$base$MFJ, infl_rate, years_forward)
    obs_sd_mfj <- tt$standard_deduction$base$MFJ
    expect_near_dollar(obs_sd_mfj, exp_sd_mfj)
    # First ordinary bracket upper (MFJ)
    exp_up1_mfj <- inflated_value(base_2026$ordinary_brackets$MFJ$upper[1], infl_rate, years_forward)
    obs_up1_mfj <- tt$ordinary_brackets$MFJ$upper[1]
    expect_near_dollar(obs_up1_mfj, exp_up1_mfj)
  }
})

test_that("Projected future years (use_provisional=FALSE) inflate from 2024 authoritative base", {
  base_2024 <- get_tax_tables(2024, use_provisional = FALSE)
  infl_rate <- 0.028
  years_check <- c(2027, 2028)
  for (yr in years_check) {
    tt <- get_tax_tables(yr, use_provisional = FALSE)
    md <- tt$metadata
    expect_equal(md$projected_from, 2024)
    years_forward <- yr - 2024
    # Standard deduction SINGLE
    exp_sd_single <- inflated_value(base_2024$standard_deduction$base$SINGLE, infl_rate, years_forward)
    obs_sd_single <- tt$standard_deduction$base$SINGLE
    expect_near_dollar(obs_sd_single, exp_sd_single)
    # First ordinary bracket upper (SINGLE)
    exp_up1_single <- inflated_value(base_2024$ordinary_brackets$SINGLE$upper[1], infl_rate, years_forward)
    obs_up1_single <- tt$ordinary_brackets$SINGLE$upper[1]
    expect_near_dollar(obs_up1_single, exp_up1_single)
  }
})

test_that("NIIT thresholds remain constant across projections", {
  # NIIT thresholds should not inflate.
  thr_2024_mfj <- niit_threshold_for(2024, "MFJ")
  years_check <- c(2027, 2028)
  for (yr in years_check) {
    thr_proj_mfj <- niit_threshold_for(yr, "MFJ")
    expect_equal(thr_proj_mfj, thr_2024_mfj)
  }
})

test_that("Metadata fields present for projected future years", {
  md_2028_prov <- tax_table_metadata(2028, use_provisional = TRUE)
  md_2028_auth <- tax_table_metadata(2028, use_provisional = FALSE)
  for (md in list(md_2028_prov, md_2028_auth)) {
    expect_true(!is.null(md$inflation_rate))
    expect_true(!is.null(md$projected_from))
    expect_equal(md$tax_year, 2028)
  }
  expect_true(md_2028_prov$projected_from != md_2028_auth$projected_from)
})
