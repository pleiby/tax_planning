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
#' @param withdrawal_strategy Optional string specifying withdrawal strategy: "fixed_percentage" (default 4%), "floor_ceiling", "rmd_only", or "none". If "none", no discretionary withdrawals occur.
#' @param withdrawal_rate Fixed percentage spending rate when withdrawal_strategy == "fixed_percentage" (e.g., 0.04 for 4% rule).
#' @param taxable_start Starting taxable account balance (used for withdrawal ordering and growth modeling).
#' @param growth_taxable Annual growth rate applied to taxable account after withdrawals.
#' @return Tibble with per-year balances, distributions, spending, and tax metrics including columns:
#'   trad_start, roth_start, taxable_start, rmd, conversion, withdrawal_* components, total_spend_after_tax,
#'   incremental_tax, eff_tax_rate_conversion, trad_end, roth_end, taxable_end, growth_trad_applied, growth_roth_applied.
#' @details Growth rates derive from either scalar inputs (growth_trad/growth_roth) or weighted expected returns
#'   if asset_expected_returns and mixes are supplied, with optional inflation and fee adjustments. Withdrawal
#'   strategies determine discretionary spending beyond mandatory RMDs and apply a naive taxable->traditional->Roth
#'   ordering (placeholder for future tax-aware optimization). All spending amounts are modeled as after-tax except
#'   traditional IRA RMD/extra amounts which have their tax impact reflected in total_tax_all.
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
                                fee_rate = NULL,
                                withdrawal_strategy = "none",
                                withdrawal_rate = 0.04,
                                taxable_start = 0,
                                growth_taxable = 0.05) {
  results <- vector("list", years)
  trad_bal <- trad_ira_start
  roth_bal <- roth_start
  taxable_bal <- taxable_start
  last_spend <- NA_real_  # For floor_ceiling strategy tracking
  conv_sched <- conversion_schedule
  if (length(conv_sched) < years) conv_sched <- c(conv_sched, rep(0, years - length(conv_sched)))

  for (yr_idx in seq_len(years)) {
    tax_year <- start_year + (yr_idx - 1)
    age_p <- age_primary + (yr_idx - 1)
    age_s <- age_spouse + (yr_idx - 1)

    # Capture start-of-year balances for reporting
    trad_start_val <- trad_bal
    roth_start_val <- roth_bal
    taxable_start_val <- taxable_bal

    # 1. RMD Computation
    # Tax logic: RMDs are taxable distributions and cannot be converted to Roth.
    # We compute RMD only when age_primary >= rmd_age. This uses end of prior year
    # balance and life expectancy factor. RMD increases AGI and IRMAA MAGI.
    rmd <- 0
    if (age_p >= rmd_age) {
      rmd <- trad_bal / compute_rmd_factor(age_p)
    }
    trad_after_rmd <- trad_bal - rmd

    # 2. Planned Conversion (bounded by remaining balance)
    # Financial note: Roth conversions move dollars from tax-deferred to tax-free,
    # creating current-year ordinary income. We limit conversion to the balance
    # after RMD, as RMD dollars are not eligible for conversion.
    planned_conv <- conv_sched[yr_idx]
    actual_conv <- min(planned_conv, trad_after_rmd)
    trad_after_conv <- trad_after_rmd - actual_conv

    # 3. Tax Scenarios
    # We compute two scenarios: with conversion and without conversion (baseline)
    # to obtain the incremental tax attributable to the conversion amount.
    # With conversion:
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
    # Without conversion (RMD only):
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

    # 4. Derive (possibly asset-mix-based) Growth Rates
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

    # 5. Apply Withdrawal Strategy (after conversions, before growth)
    # Planning note: Withdrawal strategies determine annual spending and account-specific
    # withdrawals (taxable, trad, Roth). This models the real-world decision of how much
    # to withdraw each year and from which accounts, impacting tax liability and IRMAA.
    target_spend <- 0
    withdrawal_taxable <- 0
    withdrawal_trad_rmd <- rmd  # RMD already taken from trad balance
    withdrawal_trad_extra <- 0
    withdrawal_roth <- 0
    total_spend_after_tax <- 0

    if (withdrawal_strategy != "none") {
      total_balance <- trad_after_conv + roth_bal + taxable_bal

      if (withdrawal_strategy == "fixed_percentage") {
        target_spend <- fixed_percentage_spend(total_balance = total_balance, rate = withdrawal_rate)
      } else if (withdrawal_strategy == "floor_ceiling") {
        if (is.na(last_spend)) {
          # First year: use fixed percentage as baseline
          target_spend <- fixed_percentage_spend(total_balance = total_balance, rate = withdrawal_rate)
        } else {
          infl_rate <- if (is.null(inflation_rate)) 0.02 else inflation_rate
          target_spend <- floor_ceiling_spend(last_spend = last_spend, inflation_rate = infl_rate)
        }
      } else if (withdrawal_strategy == "rmd_only") {
        target_spend <- rmd  # Just take RMD as baseline
      } else {
        stop("Unknown withdrawal_strategy: ", withdrawal_strategy)
      }

      # Apply naive withdrawal ordering: taxable → trad → Roth
      # Future enhancement: tax-aware optimization considering marginal rates and IRMAA cliffs.
      remaining_target <- max(target_spend - rmd, 0)
      order_res <- naive_withdrawal_order(
        target_spend = remaining_target,
        taxable_balance = taxable_bal,
        trad_balance = trad_after_conv,
        roth_balance = roth_bal,
        rmd = 0
      )
      withdrawal_taxable <- order_res$taxable
      withdrawal_trad_extra <- order_res$trad_extra
      withdrawal_roth <- order_res$roth

      # Update balances after withdrawals (RMD already removed earlier)
      taxable_bal <- taxable_bal - withdrawal_taxable
      trad_after_conv <- trad_after_conv - withdrawal_trad_extra
      roth_bal <- roth_bal - withdrawal_roth

      # Compute actual after-tax spending (simplified: assume taxable account withdrawals
      # and Roth are tax-free; traditional withdrawals already taxed via scenario_tax).
      # In reality, taxable account may have realized gains taxed as LTCG; we simplify here.
      total_spend_after_tax <- rmd + withdrawal_taxable + withdrawal_trad_extra + withdrawal_roth
      last_spend <- total_spend_after_tax  # Track for next year's floor_ceiling
    } else {
      # No discretionary withdrawals; still count RMD as spending
      total_spend_after_tax <- rmd
    }

    # 6. Apply Growth to Remaining Balances
    trad_end <- trad_after_conv * (1 + growth_trad_applied)
    roth_end <- (roth_bal + actual_conv) * (1 + growth_roth_applied)
    taxable_end <- taxable_bal * (1 + growth_taxable)

    results[[yr_idx]] <- tibble::tibble(
      year_index = yr_idx,
      tax_year = tax_year,
      age_primary = age_p,
      age_spouse = age_s,
      trad_start = trad_start_val,
      roth_start = roth_start_val,
      taxable_start = taxable_start_val,
      rmd = rmd,
      conversion = actual_conv,
      withdrawal_strategy = withdrawal_strategy,
      target_spend = target_spend,
      withdrawal_taxable = withdrawal_taxable,
      withdrawal_trad_rmd = withdrawal_trad_rmd,
      withdrawal_trad_extra = withdrawal_trad_extra,
      withdrawal_roth = withdrawal_roth,
      total_spend_after_tax = total_spend_after_tax,
      incremental_tax = incremental_tax,
      eff_tax_rate_conversion = eff_tax_rate_conversion,
      total_tax_all = with_conv$total_tax_all,
      trad_end = trad_end,
      roth_end = roth_end,
      taxable_end = taxable_end,
      growth_trad_applied = growth_trad_applied,
      growth_roth_applied = growth_roth_applied
    )

    # Prepare for next year
    trad_bal <- trad_end
    roth_bal <- roth_end
    taxable_bal <- taxable_end
  }

  dplyr::bind_rows(results)
}
