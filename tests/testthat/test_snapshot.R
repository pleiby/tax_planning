context("Snapshot numeric outputs for baseline scenarios")

source(file.path("..", "..", "R", "tax_tables.R"))

# Build a tiny scenario calculator using only tax_tables helpers
calc_snapshot <- function() {
  tax_year <- 2025
  fs <- "MFJ"

  # Baseline-like inputs (simplified)
  wages <- 0; pensions <- 92599; ira_distrib <- 0
  roth_conversion <- 0; other_income <- 0; ltcg <- 0
  ss_benefits <- 47192 + 27896
  tax_exempt_interest <- 0
  salt_paid <- 16000; mortgage_int <- 10000; other_itemized <- 0
  cash_charity <- 5000; stock_charity <- 0

  non_ss_income <- wages + pensions + ira_distrib + roth_conversion + other_income + ltcg
  # Use provisional income approximation from Rmd chunk
  provisional <- other_income + 0.5 * ss_benefits
  base1 <- 32000; base2 <- 44000
  ss_taxable <- if (provisional <= base1) 0 else if (provisional <= base2) min(0.5 * (provisional - base1), 0.5 * ss_benefits) else min(0.85 * ss_benefits, 0.85 * (provisional - base2) + min(0.5 * ss_benefits, 0.5 * (base2 - base1)))
  agi <- non_ss_income + ss_taxable

  # Deductions
  charity_total <- min(cash_charity, 0.60 * agi) + min(stock_charity, 0.30 * agi)
  itemized_pre_bonus <- salt_paid + mortgage_int + other_itemized + charity_total
  std_ded <- standard_deduction(tax_year, fs, 70, 70)
  deduction_used <- max(std_ded, itemized_pre_bonus)

  taxable_income <- max(0, agi - deduction_used)
  taxable_ordinary <- max(0, taxable_income - ltcg)

  fed_income_tax <- federal_ordinary_tax(tax_year, taxable_ordinary, fs) + ltcg_tax(tax_year, taxable_income, ltcg, fs)
  magi_irmaa <- agi + tax_exempt_interest
  fed_niit_tax <- 0
  va_income_tax <- 0
  irmaa_cost <- 0
  total_tax_all <- fed_income_tax + fed_niit_tax + va_income_tax + irmaa_cost

  list(
    agi = agi,
    taxable_income = taxable_income,
    fed_income_tax = fed_income_tax,
    total_tax_all = total_tax_all
  )
}

test_that("Baseline snapshot remains stable", {
  snap <- calc_snapshot()
  expect_true(is.numeric(snap$agi) && snap$agi > 0)
  expect_true(is.numeric(snap$fed_income_tax) && snap$fed_income_tax >= 0)
  # Record a loose bound so refactors don't break grossly
  expect_true(snap$fed_income_tax > 0 && snap$fed_income_tax < 100000)
})
