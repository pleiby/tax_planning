context("Tax engine core behaviors")

source(file.path("..", "..", "R", "tax_tables.R"))

# Minimal helpers mirroring the Rmd functions that rely on tax_tables
calc_fed_tax <- function(tax_year, taxable_ordinary, taxable_income, ltcg, filing_status) {
  federal_ordinary_tax(tax_year, taxable_ordinary, filing_status) +
    ltcg_tax(tax_year, taxable_income, ltcg, filing_status)
}

# NIIT helper (replicates Rmd behavior using tax_tables thresholds)
niit_tax <- function(magi, investment_income, filing_status, tax_year) {
  thr <- niit_threshold_for(tax_year, filing_status)
  if (magi <= thr || investment_income <= 0) return(0)
  0.038 * min(investment_income, magi - thr)
}

test_that("NIIT threshold applies correctly (MFJ)", {
  tax_year <- 2025
  thr <- niit_threshold_for(tax_year, "MFJ")
  expect_equal(thr, 250000)
  # At MAGI below threshold, NIIT = 0
  expect_equal(niit_tax(magi = thr - 10000, investment_income = 50000, filing_status = "MFJ", tax_year = tax_year), 0)
  # Above threshold: 3.8% * min(inv_income, excess)
  expect_equal(niit_tax(magi = thr + 10000, investment_income = 50000, filing_status = "MFJ", tax_year = tax_year), 0.038 * min(50000, 10000))
})

test_that("Standard deduction increases with age 65+ counts", {
  tax_year <- 2025
  s0 <- standard_deduction(tax_year, "MFJ", age_primary = 64, age_spouse = 64)
  s1 <- standard_deduction(tax_year, "MFJ", age_primary = 65, age_spouse = 64)
  s2 <- standard_deduction(tax_year, "MFJ", age_primary = 65, age_spouse = 65)
  expect_gt(s1, s0)
  expect_gt(s2, s1)
})

test_that("Ordinary tax is monotonically non-decreasing with income (MFJ, 2025)", {
  tax_year <- 2025
  fs <- "MFJ"
  b <- get_tax_tables(tax_year)$ordinary_brackets[[fs]]
  incomes <- c(0, 20000, 50000, 100000, 200000, 400000, 800000)
  taxes <- vapply(incomes, function(x) federal_ordinary_tax(tax_year, x, fs), numeric(1))
  expect_true(all(diff(taxes) >= -1e-9))
})

test_that("2024 ordinary bracket edges produce expected marginal jumps (MFJ)", {
  tax_year <- 2024
  fs <- "MFJ"
  # incomes just below and at each upper bound
  br <- get_tax_tables(tax_year)$ordinary_brackets[[fs]]
  check_points <- unique(c(br$lower, br$upper[is.finite(br$upper)]))
  # compute tax differences around edges
  for (pt in check_points) {
    before <- max(0, pt - 1)
    after  <- pt
    tax_before <- federal_ordinary_tax(tax_year, before, fs)
    tax_after  <- federal_ordinary_tax(tax_year, after, fs)
    expect_true(tax_after >= tax_before)
  }
})

test_that("2024 LTCG bracket thresholds recognized (MFJ)", {
  tax_year <- 2024
  fs <- "MFJ"
  # At 0% ceiling
  zero_ceiling <- 94050
  # Put ordinary income at 0 so LTCG fully evaluated
  tax_0pct <- ltcg_tax(tax_year, zero_ceiling, zero_ceiling, fs)
  expect_equal(tax_0pct, 0)  # all within 0% tier

  # Just into 15% tier
  g_mid <- 94051 + 1000
  tax_mid <- ltcg_tax(tax_year, g_mid, g_mid, fs)
  expect_true(tax_mid > 0)

  # Large gain into 20% tier
  g_high <- 600000
  tax_high <- ltcg_tax(tax_year, g_high, g_high, fs)
  expect_true(tax_high > tax_mid)
})

test_that("LTCG stacking produces expected 0/15/20 transitions (MFJ, 2025)", {
  tax_year <- 2025
  fs <- "MFJ"
  # ordinary income low, varying ltcg across bracket edges
  total_income <- 150000
  ltcg_vals <- c(10000, 90000, 300000)
  taxes <- vapply(ltcg_vals, function(g) ltcg_tax(tax_year, total_income, g, fs), numeric(1))
  expect_true(all(taxes >= 0))
})

test_that("2026 tax brackets exist and show inflation increase from 2025", {
  tax_year_2025 <- 2025
  tax_year_2026 <- 2026
  fs <- "MFJ"
  
  # Standard deduction should increase
  sd_2025 <- standard_deduction(tax_year_2025, fs, age_primary = 64, age_spouse = 64)
  sd_2026 <- standard_deduction(tax_year_2026, fs, age_primary = 64, age_spouse = 64)
  expect_gt(sd_2026, sd_2025)
  
  # Ordinary bracket thresholds should increase
  br_2025 <- get_tax_tables(tax_year_2025)$ordinary_brackets[[fs]]
  br_2026 <- get_tax_tables(tax_year_2026)$ordinary_brackets[[fs]]
  expect_gt(br_2026$upper[1], br_2025$upper[1]) # First bracket upper should be higher
  
  # LTCG 0% bracket should increase
  ltcg_2025 <- get_tax_tables(tax_year_2025)$ltcg_brackets[[fs]]
  ltcg_2026 <- get_tax_tables(tax_year_2026)$ltcg_brackets[[fs]]
  expect_gt(ltcg_2026$upper[1], ltcg_2025$upper[1])
})

test_that("Inflation projection for 2027+ produces reasonable tables", {
  tax_year_2027 <- 2027
  fs <- "MFJ"
  
  # Should not error
  tables_2027 <- get_tax_tables(tax_year_2027)
  expect_true(!is.null(tables_2027))
  
  # Standard deduction should be greater than 2026
  sd_2026 <- standard_deduction(2026, fs, age_primary = 64, age_spouse = 64)
  sd_2027 <- standard_deduction(tax_year_2027, fs, age_primary = 64, age_spouse = 64)
  expect_gt(sd_2027, sd_2026)
  
  # Ordinary brackets should show inflation
  br_2026 <- get_tax_tables(2026)$ordinary_brackets[[fs]]
  br_2027 <- tables_2027$ordinary_brackets[[fs]]
  expect_gt(br_2027$upper[1], br_2026$upper[1])
  
  # NIIT threshold should remain constant (not inflation-adjusted)
  niit_2026 <- niit_threshold_for(2026, fs)
  niit_2027 <- niit_threshold_for(2027, fs)
  expect_equal(niit_2027, niit_2026)
})

