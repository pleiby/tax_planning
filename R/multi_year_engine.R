# Multi-year Roth conversion + RMD simulation engine
# Depends on tax_tables.R and scenario_engine.R (scenario_tax)
# Provides: compute_rmd_factor(age), simulate_multi_year(...)

#' RMD life expectancy factor (Uniform Lifetime Table simplified subset)
#' Source: IRS Pub. 590-B (2024 values similar; factors adjusted minimally for demonstration)
#' @param age Age of the account owner during the distribution year
#' @return Life expectancy factor; RMD = prior_year_end_balance / factor
compute_rmd_factor <- function(age) {
  # Subset of table for ages 73-90; extend as needed
  factors <- c(
    '73'=26.5,'74'=25.5,'75'=24.7,'76'=23.8,'77'=22.9,'78'=22.0,'79'=21.1,'80'=20.2,
    '81'=19.4,'82'=18.5,'83'=17.7,'84'=16.8,'85'=16.0,'86'=15.2,'87'=14.4,'88'=13.7,
    '89'=12.9,'90'=12.2,'91'=11.5,'92'=10.8,'93'=10.1,'94'=9.5,'95'=8.9,'96'=8.4,'97'=7.8,'98'=7.3,'99'=6.8,'100'=6.4
  ) # Source: IRS Pub. 590-B (2024)
  key <- as.character(age)
  if (!key %in% names(factors)) stop("RMD factor not available for age ", age)
  factors[[key]]
}

#' Simulate multi-year Roth conversion and RMD strategy
#'
#' Order of operations per year:
#' 1. Determine RMD if age_primary >= rmd_age.
#' 2. Apply RMD (taxable) distribution.
#' 3. Apply planned Roth conversion from remaining traditional IRA (cannot include RMD amount).
#' 4. Compute taxes via scenario_tax for with-conversion and without-conversion cases.
#' 5. Grow remaining traditional IRA and Roth IRA by specified growth rates.
#'
#' @param baseline_inputs List of static annual inputs (pensions, ss_benefits, salt_paid, etc.) used by scenario_tax.
#' @param years Number of years to simulate.
#' @param start_year Starting tax year (e.g., 2025).
#' @param filing_status Filing status code.
#' @param age_primary Starting age of primary.
#' @param age_spouse Starting age of spouse.
#' @param trad_ira_start Starting traditional IRA balance at beginning of first year.
#' @param roth_start Starting Roth IRA balance.
#' @param conversion_schedule Numeric vector of planned conversions per year (length >= years). Excess entries ignored.
#' @param growth_trad Annual growth rate for traditional IRA after distributions.
#' @param growth_roth Annual growth rate for Roth IRA after conversion.
#' @param rmd_age Age at which RMDs begin (current law 73).
#' @return Tibble with per-year balances, distributions, and tax metrics.
simulate_multi_year <- function(baseline_inputs,
                                years,
                                start_year,
                                filing_status,
                                age_primary,
                                age_spouse,
                                trad_ira_start,
                                roth_start,
                                conversion_schedule,
                                growth_trad = 0.05,
                                growth_roth = 0.05,
                                rmd_age = 73) {
  results <- vector("list", years)
  trad_bal <- trad_ira_start
  roth_bal <- roth_start
  conv_sched <- conversion_schedule
  if (length(conv_sched) < years) conv_sched <- c(conv_sched, rep(0, years - length(conv_sched)))

  for (yr_idx in seq_len(years)) {
    tax_year <- start_year + (yr_idx - 1)  # Use actual tax year for each simulation year
    age_p <- age_primary + (yr_idx - 1)
    age_s <- age_spouse + (yr_idx - 1)

    # 1. RMD
    rmd <- 0
    if (age_p >= rmd_age) {
      rmd <- trad_bal / compute_rmd_factor(age_p)
    }
    trad_after_rmd <- trad_bal - rmd

    # 2. Planned conversion (bounded by remaining balance)
    planned_conv <- conv_sched[yr_idx]
    actual_conv <- min(planned_conv, trad_after_rmd)
    trad_after_conv <- trad_after_rmd - actual_conv

    # 3. Tax scenarios
    # With conversion
    with_conv <- scenario_tax(
      wages = baseline_inputs$wages,
      pensions = baseline_inputs$pensions,
      ira_distrib = rmd,
      roth_conversion = actual_conv,
      other_income = baseline_inputs$other_income,
      ltcg = baseline_inputs$ltcg,
      ss_benefits = baseline_inputs$ss_benefits,
      tax_exempt_interest = baseline_inputs$tax_exempt_interest,
      salt_paid = baseline_inputs$salt_paid,
      mortgage_int = baseline_inputs$mortgage_int,
      other_itemized = baseline_inputs$other_itemized,
      cash_charity = baseline_inputs$cash_charity,
      stock_charity = baseline_inputs$stock_charity,
      filing_status = filing_status,
      age_primary = age_p,
      age_spouse = age_s,
      tax_year = tax_year
    )
    # Without conversion (rmd only)
    without_conv <- scenario_tax(
      wages = baseline_inputs$wages,
      pensions = baseline_inputs$pensions,
      ira_distrib = rmd,
      roth_conversion = 0,
      other_income = baseline_inputs$other_income,
      ltcg = baseline_inputs$ltcg,
      ss_benefits = baseline_inputs$ss_benefits,
      tax_exempt_interest = baseline_inputs$tax_exempt_interest,
      salt_paid = baseline_inputs$salt_paid,
      mortgage_int = baseline_inputs$mortgage_int,
      other_itemized = baseline_inputs$other_itemized,
      cash_charity = baseline_inputs$cash_charity,
      stock_charity = baseline_inputs$stock_charity,
      filing_status = filing_status,
      age_primary = age_p,
      age_spouse = age_s,
      tax_year = tax_year
    )

    incremental_tax <- with_conv$total_tax_all - without_conv$total_tax_all
    eff_tax_rate_conversion <- if (actual_conv > 0) incremental_tax / actual_conv else NA_real_

    # 4. Apply growth
    trad_end <- trad_after_conv * (1 + growth_trad)
    roth_end <- (roth_bal + actual_conv) * (1 + growth_roth)

    results[[yr_idx]] <- tibble::tibble(
      year_index = yr_idx,
      tax_year = tax_year,
      age_primary = age_p,
      age_spouse = age_s,
      trad_start = trad_bal,
      roth_start = roth_bal,
      rmd = rmd,
      conversion = actual_conv,
      incremental_tax = incremental_tax,
      eff_tax_rate_conversion = eff_tax_rate_conversion,
      total_tax_all = with_conv$total_tax_all,
      trad_end = trad_end,
      roth_end = roth_end
    )

    # Update balances for next iteration
    trad_bal <- trad_end
    roth_bal <- roth_end
  }

  dplyr::bind_rows(results)
}
