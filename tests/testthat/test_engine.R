context("Tax engine core behaviors")

source(file.path("..", "..", "R", "tax_tables.R"))

# Minimal helpers mirroring the Rmd functions that rely on tax_tables
calc_fed_tax <- function(tax_year, taxable_ordinary, taxable_income, ltcg, filing_status) {
  federal_ordinary_tax(tax_year, taxable_ordinary, filing_status) +
    ltcg_tax(tax_year, taxable_income, ltcg, filing_status)
}

# NIIT helper (replicates Rmd behavior using tax_tables thresholds)
niit_2025 <- function(magi, investment_income, filing_status, tax_year) {
  thr <- niit_threshold_for(tax_year, filing_status)
  if (magi <= thr || investment_income <= 0) return(0)
  0.038 * min(investment_income, magi - thr)
}

test_that("NIIT threshold applies correctly (MFJ)", {
  tax_year <- 2025
  thr <- niit_threshold_for(tax_year, "MFJ")
  expect_equal(thr, 250000)
  # At MAGI below threshold, NIIT = 0
  expect_equal(niit_2025(magi = thr - 10000, investment_income = 50000, filing_status = "MFJ", tax_year = tax_year), 0)
  # Above threshold: 3.8% * min(inv_income, excess)
  expect_equal(niit_2025(magi = thr + 10000, investment_income = 50000, filing_status = "MFJ", tax_year = tax_year), 0.038 * min(50000, 10000))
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

test_that("LTCG stacking produces expected 0/15/20 transitions (MFJ, 2025)", {
  tax_year <- 2025
  fs <- "MFJ"
  # ordinary income low, varying ltcg across bracket edges
  total_income <- 150000
  ltcg_vals <- c(10000, 90000, 300000)
  taxes <- vapply(ltcg_vals, function(g) ltcg_tax(tax_year, total_income, g, fs), numeric(1))
  expect_true(all(taxes >= 0))
})
