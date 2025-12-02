# Test withdrawal strategy integration into multi-year simulation

test_that("simulate_multi_year runs with no withdrawal strategy (RMD still counts as spend)", {
  baseline <- list(
    wages = 0, pensions = 30000, ira_distrib = 0, other_income = 0, ltcg = 0,
    ss_benefits = 40000, tax_exempt_interest = 0, salt_paid = 10000,
    mortgage_int = 0, other_itemized = 0, cash_charity = 2000, stock_charity = 0
  )
  
  res <- simulate_multi_year(
    baseline_inputs = baseline,
    years = 3,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    conversion_schedule = c(0, 0, 0),
    withdrawal_strategy = "none"
  )
  
  expect_equal(nrow(res), 3)
  expect_equal(res$withdrawal_strategy, rep("none", 3))
  expect_equal(res$target_spend, rep(0, 3))
  # Only year 1 (pre-RMD age) has zero spend; later years include mandatory RMD
  expect_equal(res$total_spend_after_tax[1], 0)
  expect_equal(res$total_spend_after_tax[-1], res$rmd[-1])
})

test_that("fixed_percentage withdrawal strategy works", {
  baseline <- list(
    wages = 0, pensions = 30000, ira_distrib = 0, other_income = 0, ltcg = 0,
    ss_benefits = 40000, tax_exempt_interest = 0, salt_paid = 10000,
    mortgage_int = 0, other_itemized = 0, cash_charity = 2000, stock_charity = 0
  )
  
  res <- simulate_multi_year(
    baseline_inputs = baseline,
    years = 3,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    taxable_start = 100000,
    conversion_schedule = c(0, 0, 0),
    withdrawal_strategy = "fixed_percentage",
    withdrawal_rate = 0.04
  )
  
  expect_equal(nrow(res), 3)
  expect_equal(res$withdrawal_strategy, rep("fixed_percentage", 3))
  
  # Year 1: Total balance = 500k + 100k + 100k = 700k, 4% = 28k
  expect_true(res$target_spend[1] > 27000 && res$target_spend[1] < 29000)
  expect_true(res$total_spend_after_tax[1] > 0)
  
  # Spending should change as portfolio grows/shrinks
  expect_false(all(res$target_spend == res$target_spend[1]))
})

test_that("floor_ceiling withdrawal strategy works", {
  baseline <- list(
    wages = 0, pensions = 30000, ira_distrib = 0, other_income = 0, ltcg = 0,
    ss_benefits = 40000, tax_exempt_interest = 0, salt_paid = 10000,
    mortgage_int = 0, other_itemized = 0, cash_charity = 2000, stock_charity = 0
  )
  
  res <- simulate_multi_year(
    baseline_inputs = baseline,
    years = 3,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    taxable_start = 100000,
    conversion_schedule = c(0, 0, 0),
    withdrawal_strategy = "floor_ceiling",
    withdrawal_rate = 0.04,
    inflation_rate = 0.02
  )
  
  expect_equal(nrow(res), 3)
  expect_equal(res$withdrawal_strategy, rep("floor_ceiling", 3))
  
  # Year 1: Uses fixed percentage as baseline
  expect_true(res$target_spend[1] > 27000 && res$target_spend[1] < 29000)
  
  # Year 2+: Should adjust for inflation with bounds
  # Spending should be relatively stable (inflation-adjusted)
  expect_true(all(res$target_spend > 0))
})

test_that("rmd_only withdrawal strategy works", {
  baseline <- list(
    wages = 0, pensions = 30000, ira_distrib = 0, other_income = 0, ltcg = 0,
    ss_benefits = 40000, tax_exempt_interest = 0, salt_paid = 10000,
    mortgage_int = 0, other_itemized = 0, cash_charity = 2000, stock_charity = 0
  )
  
  res <- simulate_multi_year(
    baseline_inputs = baseline,
    years = 3,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 73,  # RMD age
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    taxable_start = 100000,
    conversion_schedule = c(0, 0, 0),
    withdrawal_strategy = "rmd_only"
  )
  
  expect_equal(nrow(res), 3)
  expect_equal(res$withdrawal_strategy, rep("rmd_only", 3))
  
  # Target spend should equal RMD amount
  expect_equal(res$target_spend, res$rmd)
  expect_true(all(res$rmd > 0))
  expect_true(all(res$total_spend_after_tax > 0))
})

test_that("withdrawals deplete accounts in correct order", {
  baseline <- list(
    wages = 0, pensions = 0, ira_distrib = 0, other_income = 0, ltcg = 0,
    ss_benefits = 0, tax_exempt_interest = 0, salt_paid = 0,
    mortgage_int = 0, other_itemized = 0, cash_charity = 0, stock_charity = 0
  )
  
  res <- simulate_multi_year(
    baseline_inputs = baseline,
    years = 3,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 100000,
    roth_start = 100000,
    taxable_start = 30000,  # Small taxable account
    conversion_schedule = c(0, 0, 0),
    withdrawal_strategy = "fixed_percentage",
    withdrawal_rate = 0.04,
    growth_trad = 0.05,
    growth_roth = 0.05,
    growth_taxable = 0.05
  )
  
  expect_equal(nrow(res), 3)
  
  # Year 1: Taxable should be depleted first
  expect_true(res$withdrawal_taxable[1] > 0)
  expect_true(res$taxable_end[1] < res$taxable_start[1])
  
  # Traditional and Roth withdrawals should occur as needed
  total_withdrawn <- res$withdrawal_taxable + res$withdrawal_trad_rmd + 
    res$withdrawal_trad_extra + res$withdrawal_roth
  expect_true(all(total_withdrawn > 0))
})

test_that("withdrawal integration handles RMDs correctly", {
  baseline <- list(
    wages = 0, pensions = 30000, ira_distrib = 0, other_income = 0, ltcg = 0,
    ss_benefits = 40000, tax_exempt_interest = 0, salt_paid = 10000,
    mortgage_int = 0, other_itemized = 0, cash_charity = 2000, stock_charity = 0
  )
  
  res <- simulate_multi_year(
    baseline_inputs = baseline,
    years = 2,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 73,  # RMD age
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    taxable_start = 50000,
    conversion_schedule = c(0, 0),
    withdrawal_strategy = "fixed_percentage",
    withdrawal_rate = 0.03
  )
  
  # RMD should be computed and counted as withdrawal
  expect_true(all(res$rmd > 0))
  expect_equal(res$withdrawal_trad_rmd, res$rmd)
  
  # Total spend should include RMD
  expect_true(all(res$total_spend_after_tax >= res$rmd))
})

test_that("withdrawal strategy with conversions works correctly", {
  baseline <- list(
    wages = 0, pensions = 30000, ira_distrib = 0, other_income = 0, ltcg = 0,
    ss_benefits = 40000, tax_exempt_interest = 0, salt_paid = 10000,
    mortgage_int = 0, other_itemized = 0, cash_charity = 2000, stock_charity = 0
  )
  
  res <- simulate_multi_year(
    baseline_inputs = baseline,
    years = 3,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    taxable_start = 100000,
    conversion_schedule = c(50000, 50000, 50000),
    withdrawal_strategy = "fixed_percentage",
    withdrawal_rate = 0.04
  )
  
  # Conversions and withdrawals should both occur
  expect_true(all(res$conversion > 0))
  expect_true(all(res$total_spend_after_tax > 0))
  
  # Traditional balance should decrease from both conversions and withdrawals
  # Roth should increase from conversions but may decrease from withdrawals
  expect_true(res$trad_end[1] < res$trad_start[1])
  expect_true(res$roth_end[3] > res$roth_start[1])
})

test_that("withdrawal output columns are present and valid", {
  baseline <- list(
    wages = 0, pensions = 30000, ira_distrib = 0, other_income = 0, ltcg = 0,
    ss_benefits = 40000, tax_exempt_interest = 0, salt_paid = 10000,
    mortgage_int = 0, other_itemized = 0, cash_charity = 2000, stock_charity = 0
  )
  
  res <- simulate_multi_year(
    baseline_inputs = baseline,
    years = 2,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 73,
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    taxable_start = 100000,
    conversion_schedule = c(0, 0),
    withdrawal_strategy = "fixed_percentage"
  )
  
  # Check all new columns exist
  expected_cols <- c("withdrawal_strategy", "target_spend", "withdrawal_taxable",
                     "withdrawal_trad_rmd", "withdrawal_trad_extra", 
                     "withdrawal_roth", "total_spend_after_tax", "taxable_start", "taxable_end")
  expect_true(all(expected_cols %in% names(res)))
  
  # Check column types
  expect_type(res$target_spend, "double")
  expect_type(res$withdrawal_taxable, "double")
  expect_type(res$withdrawal_trad_rmd, "double")
  expect_type(res$withdrawal_trad_extra, "double")
  expect_type(res$withdrawal_roth, "double")
  expect_type(res$total_spend_after_tax, "double")
  
  # All withdrawal amounts should be non-negative
  expect_true(all(res$target_spend >= 0))
  expect_true(all(res$withdrawal_taxable >= 0))
  expect_true(all(res$withdrawal_trad_rmd >= 0))
  expect_true(all(res$withdrawal_trad_extra >= 0))
  expect_true(all(res$withdrawal_roth >= 0))
  expect_true(all(res$total_spend_after_tax >= 0))
})
