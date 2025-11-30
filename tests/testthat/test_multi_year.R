context("Multi-year engine behavior")

source(file.path("..", "..", "R", "tax_tables.R"))
source(file.path("..", "..", "R", "scenario_engine.R"))
source(file.path("..", "..", "R", "multi_year_engine.R"))

baseline_inputs <- list(
  wages = 0,
  pensions = 30000,
  ira_distrib = 0,
  other_income = 0,
  ltcg = 0,
  ss_benefits = 40000,
  tax_exempt_interest = 0,
  salt_paid = 10000,
  mortgage_int = 0,
  other_itemized = 0,
  cash_charity = 2000,
  stock_charity = 0
)

test_that("simulate_multi_year reduces trad IRA with conversions", {
  sim <- simulate_multi_year(
    baseline_inputs = baseline_inputs,
    years = 2,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    conversion_schedule = c(50000, 60000, 70000),
    growth_trad = 0.00,
    growth_roth = 0.00,
    rmd_age = 73
  )
  # Year 1: age 72 no RMD yet, conversion 50k
  expect_equal(sim$rmd[1], 0)
  expect_equal(sim$conversion[1], 50000)
  # Year 2: age 73 RMD kicks in > 0
  expect_true(sim$rmd[2] > 0)
  # trad_end should decline
  expect_true(sim$trad_end[2] < sim$trad_end[1])
})

test_that("Effective tax rate NA when no conversion", {
  sim <- simulate_multi_year(
    baseline_inputs = baseline_inputs,
    years = 1,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 73,
    age_spouse = 70,
    trad_ira_start = 200000,
    roth_start = 50000,
    conversion_schedule = c(0, 0),
    growth_trad = 0.00,
    growth_roth = 0.00,
    rmd_age = 73
  )
  expect_true(is.na(sim$eff_tax_rate_conversion[1]))
})

test_that("Multi-year simulation uses actual tax years with inflation", {
  sim <- simulate_multi_year(
    baseline_inputs = baseline_inputs,
    years = 3,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    conversion_schedule = c(50000, 50000, 50000),
    growth_trad = 0.05,
    growth_roth = 0.05,
    rmd_age = 73
  )
  # Verify tax years increment
  expect_equal(sim$tax_year[1], 2025)
  expect_equal(sim$tax_year[2], 2026)
  expect_equal(sim$tax_year[3], 2027)
  
  # Tax should vary slightly due to bracket inflation even with same conversion
  expect_true(sim$total_tax_all[1] != sim$total_tax_all[2] || sim$total_tax_all[2] != sim$total_tax_all[3])
})

