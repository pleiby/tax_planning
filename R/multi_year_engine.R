# Multi-year Roth conversion + RMD simulation engine
# Depends on tax_tables.R and scenario_engine.R (scenario_tax)
# Provides: compute_rmd_factor(age), simulate_multi_year(...)

#' RMD life expectancy factor (Uniform Lifetime Table simplified subset)
#' Source: IRS Pub. 590-B (2024 values similar; factors adjusted minimally for demonstration)
#' @param age Age of the account owner during the distribution year
#' @return Life expectancy factor; RMD = prior_year_end_balance / factor
#' @export
compute_rmd_factor <- function(age) {
  # Subset of table for ages 73-90; extend as needed
  # Financial note: RMD (Required Minimum Distribution) is computed as
  # prior_year_end_balance divided by a life expectancy factor.
  # Using IRS Uniform Lifetime Table here (simplified), which approximates
  # distribution pace for account owners. This is a planning approximation,
  # not advice; refer to official IRS tables for exact values.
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
#' @param asset_expected_returns Optional named numeric vector of expected annual nominal returns (e.g. c(stocks=0.07, bonds=0.03)).
#' @param trad_asset_mix Optional named numeric vector of weights summing to 1 for traditional IRA asset allocation (names must match asset_expected_returns). Static mix.
#' @param roth_asset_mix Optional named numeric vector of weights summing to 1 for Roth IRA asset allocation. Static mix.
#' @param trad_mix_schedule Optional list of year-indexed mixes (glide path) for traditional IRA; each element is a named weight vector summing to 1.
#' @param roth_mix_schedule Optional list of year-indexed mixes (glide path) for Roth IRA; each element is a named weight vector summing to 1.
#' @param inflation_rate Optional annual inflation rate; if supplied, expected returns are converted to real by subtracting this value.
#' @param fee_rate Optional annual fee drag applied equally to both accounts after inflation adjustment.
#' @return Tibble with per-year balances, distributions, and tax metrics.
#' @details If asset mix parameters and expected returns are supplied, per-year growth rates are derived as the weighted sum of expected returns (optionally adjusted for inflation and fees). Otherwise the scalar growth_trad / growth_roth values are used. Applied growth rates are reported in columns `growth_trad_applied` and `growth_roth_applied`.
#' @examples
#' asset_returns <- c(stocks = 0.08, bonds = 0.03, cash = 0.01)
#' trad_mix <- c(stocks = 0.60, bonds = 0.30, cash = 0.10)
#' roth_mix <- c(stocks = 0.80, bonds = 0.15, cash = 0.05)
#' simulate_multi_year(
#'   baseline_inputs = list(wages=0,pensions=30000,ira_distrib=0,other_income=0,ltcg=0,
#'     ss_benefits=40000,tax_exempt_interest=0,salt_paid=10000,mortgage_int=0,other_itemized=0,
#'     cash_charity=2000,stock_charity=0),
#'   years = 2,
#'   start_year = 2025,
#'   filing_status = "MFJ",
#'   age_primary = 72,
#'   age_spouse = 70,
#'   trad_ira_start = 500000,
#'   roth_start = 100000,
#'   conversion_schedule = c(50000,50000),
#'   asset_expected_returns = asset_returns,
#'   trad_asset_mix = trad_mix,
#'   roth_asset_mix = roth_mix,
#'   inflation_rate = 0.02,
#'   fee_rate = 0.001
#' )
#' @export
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
                                rmd_age = 73,
                                asset_expected_returns = NULL,
                                trad_asset_mix = NULL,
                                roth_asset_mix = NULL,
                                trad_mix_schedule = NULL,
                                roth_mix_schedule = NULL,
                                inflation_rate = NULL,
                                fee_rate = NULL) {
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
    # Tax logic: RMDs are taxable distributions and cannot be converted to Roth.
    # We compute RMD only when age_primary >= rmd_age. This uses end of prior year
    # balance and life expectancy factor. RMD increases AGI and IRMAA MAGI.
    rmd <- 0
    if (age_p >= rmd_age) {
      rmd <- trad_bal / compute_rmd_factor(age_p)
    }
    trad_after_rmd <- trad_bal - rmd

    # 2. Planned conversion (bounded by remaining balance)
    # Financial note: Roth conversions move dollars from tax-deferred to tax-free,
    # creating current-year ordinary income. We limit conversion to the balance
    # after RMD, as RMD dollars are not eligible for conversion.
    planned_conv <- conv_sched[yr_idx]
    actual_conv <- min(planned_conv, trad_after_rmd)
    trad_after_conv <- trad_after_rmd - actual_conv

    # 3. Tax scenarios
    # We compute two scenarios: with conversion and without conversion (baseline)
    # to obtain the incremental tax attributable to the conversion amount.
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

    # Incremental effective tax rate on the conversion is a key planning metric.
    incremental_tax <- with_conv$total_tax_all - without_conv$total_tax_all
    eff_tax_rate_conversion <- if (actual_conv > 0) incremental_tax / actual_conv else NA_real_

    # 4. Derive (possibly asset-mix-based) growth rates
    # Investment logic: Annual account growth can be modeled as a weighted average
    # of asset-class expected returns, optionally adjusted for inflation (to get real)
    # and for fees (expense drag). This keeps tax planning connected to portfolio
    # assumptions without requiring full stochastic modeling.
    growth_trad_applied <- growth_trad
    growth_roth_applied <- growth_roth
    if (!is.null(asset_expected_returns)) {
      # Determine mixes for this year: either static mix or from schedules (glide path)
      trad_mix_year <- trad_asset_mix
      roth_mix_year <- roth_asset_mix
      if (!is.null(trad_mix_schedule)) {
        if (yr_idx <= length(trad_mix_schedule)) trad_mix_year <- trad_mix_schedule[[yr_idx]]
      }
      if (!is.null(roth_mix_schedule)) {
        if (yr_idx <= length(roth_mix_schedule)) roth_mix_year <- roth_mix_schedule[[yr_idx]]
      }

      # Traditional account mix override
      if (!is.null(trad_mix_year)) {
        if (abs(sum(trad_mix_year) - 1) > 1e-6) stop("trad_asset_mix weights must sum to 1.")
        missing_trad <- setdiff(names(trad_mix_year), names(asset_expected_returns))
        if (length(missing_trad)) stop("Missing expected returns for trad assets: ", paste(missing_trad, collapse = ", "))
        growth_trad_applied <- sum(trad_mix_year * asset_expected_returns[names(trad_mix_year)])
      }
      # Roth account mix override
      if (!is.null(roth_mix_year)) {
        if (abs(sum(roth_mix_year) - 1) > 1e-6) stop("roth_asset_mix weights must sum to 1.")
        missing_roth <- setdiff(names(roth_mix_year), names(asset_expected_returns))
        if (length(missing_roth)) stop("Missing expected returns for roth assets: ", paste(missing_roth, collapse = ", "))
        growth_roth_applied <- sum(roth_mix_year * asset_expected_returns[names(roth_mix_year)])
      }
    }
    # Adjust for inflation (convert nominal expected returns to real) if provided
    if (!is.null(inflation_rate)) {
      growth_trad_applied <- growth_trad_applied - inflation_rate
      growth_roth_applied <- growth_roth_applied - inflation_rate
    }
    # Adjust for fee drag if provided
    if (!is.null(fee_rate)) {
      growth_trad_applied <- growth_trad_applied - fee_rate
      growth_roth_applied <- growth_roth_applied - fee_rate
    }
    # Prevent pathological collapse beyond -99%
    growth_trad_applied <- max(growth_trad_applied, -0.99)
    growth_roth_applied <- max(growth_roth_applied, -0.99)

    # Apply growth
    trad_end <- trad_after_conv * (1 + growth_trad_applied)
    roth_end <- (roth_bal + actual_conv) * (1 + growth_roth_applied)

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
      roth_end = roth_end,
      growth_trad_applied = growth_trad_applied,
      growth_roth_applied = growth_roth_applied
    )

    # Update balances for next iteration (start-of-next-year balances)
    trad_bal <- trad_end
    roth_bal <- roth_end
  }

  dplyr::bind_rows(results)
}
