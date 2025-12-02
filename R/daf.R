#' @title Donor-Advised Fund (DAF) Analysis Functions
#' @description Functions for analyzing tax benefits of DAF contributions combined with Roth conversions.
#' Models cash gifts, appreciated stock donations, and avoided capital gains tax.
#' @name daf
NULL

# Silence NSE notes from dplyr/tidyr
utils::globalVariables(c(
  "wages", "pensions", "ira_distrib", "roth_conversion", "other_income",
  "ltcg", "ss_benefits", "tax_exempt_interest", "salt_paid", "mortgage_int",
  "other_itemized", "daf_cash", "daf_stock_fmv", "filing_status",
  "age_primary", "age_spouse", "calc", "taxable_income", "magi_niit",
  "total_tax_all", "incremental_tax_vs_baseline"
))

#' Calculate marginal long-term capital gains tax rate
#' @description Approximates marginal LTCG rate by computing tax with and without $1 additional gain.
#' @param tax_year Tax year for rate schedule lookup
#' @param total_taxable_income Total taxable income including capital gains
#' @param ltcg_amt Long-term capital gains amount
#' @param filing_status Filing status code (MFJ, SINGLE, MFS, HOH)
#' @return Marginal LTCG rate (0, 0.15, or 0.20)
#' @keywords internal
marginal_ltcg_rate <- function(tax_year, total_taxable_income, ltcg_amt, filing_status) {
  base_tax <- ltcg_tax(tax_year, total_taxable_income, ltcg_amt, filing_status)
  plus_tax <- ltcg_tax(tax_year, total_taxable_income + 1, ltcg_amt + 1, filing_status)
  rate <- plus_tax - base_tax
  max(0, min(0.20, rate))
}

#' Generate grid of DAF and Roth conversion scenarios with tax calculations
#' @description Creates Cartesian product of conversion amounts, cash gifts, and stock gifts.
#' Computes total tax for each scenario including avoided capital gains from stock donations.
#' @param baseline_inputs List with static annual inputs (wages, pensions, ss_benefits, etc.)
#' @param conv_seq Numeric vector of Roth conversion amounts to test
#' @param daf_cash_seq Numeric vector of DAF cash contribution amounts
#' @param daf_stock_fmv_seq Numeric vector of DAF appreciated stock fair market values
#' @param daf_stock_basis Cost basis of donated stock (constant across grid)
#' @param filing_status Filing status code
#' @param age_primary Age of primary taxpayer
#' @param age_spouse Age of spouse (NA if not applicable)
#' @param tax_year Tax year for rate schedule lookups
#' @return Tibble with one row per scenario, including tax components and avoided tax calculations
#' @export
run_daf_conversion_grid <- function(baseline_inputs,
                                    conv_seq,
                                    daf_cash_seq,
                                    daf_stock_fmv_seq,
                                    daf_stock_basis,
                                    filing_status,
                                    age_primary,
                                    age_spouse,
                                    tax_year) {
  grid <- tibble::tibble(
    roth_conversion = rep(conv_seq, each = length(daf_cash_seq) * length(daf_stock_fmv_seq)),
    daf_cash = rep(rep(daf_cash_seq, each = length(daf_stock_fmv_seq)), times = length(conv_seq)),
    daf_stock_fmv = rep(daf_stock_fmv_seq, times = length(conv_seq) * length(daf_cash_seq))
  ) %>%
    dplyr::mutate(
      wages          = baseline_inputs$wages,
      pensions       = baseline_inputs$pensions,
      ira_distrib    = baseline_inputs$ira_distrib,
      other_income   = baseline_inputs$other_income,
      tax_exempt_interest = baseline_inputs$tax_exempt_interest,
      ltcg           = baseline_inputs$ltcg,
      ss_benefits    = baseline_inputs$ss_benefits,
      salt_paid      = baseline_inputs$salt_paid,
      mortgage_int   = baseline_inputs$mortgage_int,
      other_itemized = baseline_inputs$other_itemized,
      filing_status  = filing_status,
      age_primary    = age_primary,
      age_spouse     = age_spouse
    )

  results <- grid %>%
    dplyr::rowwise() %>%
    dplyr::mutate(
      calc = list(
        scenario_tax(
          wages, pensions, ira_distrib, roth_conversion,
          other_income, ltcg, ss_benefits,
          tax_exempt_interest,
          salt_paid, mortgage_int, other_itemized,
          daf_cash, daf_stock_fmv,
          filing_status, age_primary, age_spouse,
          tax_year
        )
      )
    ) %>%
    dplyr::ungroup() %>%
    dplyr::select(daf_cash, daf_stock_fmv, ltcg, calc) %>%
    tidyr::unnest(calc)

  baseline_row <- scenario_tax(
    baseline_inputs$wages, baseline_inputs$pensions, baseline_inputs$ira_distrib, 0,
    baseline_inputs$other_income, baseline_inputs$ltcg, baseline_inputs$ss_benefits,
    baseline_inputs$tax_exempt_interest,
    baseline_inputs$salt_paid, baseline_inputs$mortgage_int, baseline_inputs$other_itemized,
    0, 0,
    filing_status, age_primary, age_spouse,
    tax_year
  )

  baseline_total_tax <- baseline_row$total_tax_all

  results <- results %>%
    dplyr::rowwise() %>%
    dplyr::mutate(
      embedded_gain = max(0, daf_stock_fmv - daf_stock_basis),
      m_ltcg_rate = marginal_ltcg_rate(tax_year, taxable_income, ltcg, filing_status),
      avoided_fed_ltcg = embedded_gain * m_ltcg_rate,
      niit_thr = niit_threshold_for(tax_year, filing_status),
      avoided_niit = dplyr::if_else(magi_niit > niit_thr, 0.038 * min(embedded_gain, magi_niit - niit_thr), 0),
      m_va_rate = {
        base <- va_tax(taxable_income - ltcg, filing_status, tax_year)
        plus <- va_tax(taxable_income - ltcg + 1, filing_status, tax_year)
        max(0, plus - base)
      },
      avoided_state = embedded_gain * m_va_rate,
      incremental_tax_vs_baseline = total_tax_all - baseline_total_tax,
      eff_rate_on_conversion = dplyr::if_else(
        roth_conversion > 0,
        incremental_tax_vs_baseline / roth_conversion,
        NA_real_
      )
    ) %>%
    dplyr::ungroup()

  results
}

#' Create heatmap visualization of DAF tax benefits
#' @description Generates ggplot2 heatmap showing incremental tax relative to baseline scenario.
#' Useful for identifying optimal DAF contribution and Roth conversion combinations.
#' @param daf_results Tibble returned from `run_daf_conversion_grid()`
#' @param show_baseline_contour Logical; if TRUE, overlays contour line at zero incremental tax (break-even)
#' @return ggplot2 object with roth_conversion on x-axis, daf_stock_fmv on y-axis, and tax delta as fill
#' @export
plot_daf_offset_heatmap <- function(daf_results, show_baseline_contour = FALSE) {
  df <- daf_results %>% dplyr::filter(roth_conversion > 0)
  
  p <- ggplot2::ggplot(df, ggplot2::aes(x = roth_conversion/1000, y = daf_stock_fmv/1000, fill = incremental_tax_vs_baseline)) +
    ggplot2::geom_tile() +
    ggplot2::scale_fill_gradient2(
      low = "#2166ac", mid = "white", high = "#b2182b", midpoint = 0,
      name = "Incremental tax ($)",
      labels = scales::dollar
    ) +
    ggplot2::labs(
      x = "Roth conversion (thousands)", 
      y = "DAF appreciated stock FMV (thousands)", 
      title = "DAF Offset Heatmap: Incremental Tax vs Baseline",
      subtitle = "White = break-even; blue = tax savings; red = higher tax"
    ) +
    ggplot2::theme_minimal()
  
  if (show_baseline_contour) {
    p <- p + ggplot2::geom_contour(
      ggplot2::aes(z = incremental_tax_vs_baseline), 
      breaks = 0, 
      color = "black", 
      linewidth = 0.8,
      linetype = "dashed"
    )
  }
  
  p
}
