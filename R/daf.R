# DAF-related functions extracted from Rmd for test reuse

# Silence NSE notes from dplyr/tidyr
utils::globalVariables(c(
  "wages", "pensions", "ira_distrib", "roth_conversion", "other_income",
  "ltcg", "ss_benefits", "tax_exempt_interest", "salt_paid", "mortgage_int",
  "other_itemized", "daf_cash", "daf_stock_fmv", "filing_status",
  "age_primary", "age_spouse", "calc", "taxable_income", "magi",
  "total_tax_all", "incremental_tax_vs_baseline"
))

#' Marginal LTCG rate approximation
#' @param tax_year Integer tax year
#' @param total_taxable_income Total taxable income
#' @param ltcg_amt Long-term capital gains amount
#' @param filing_status Filing status code
#' @return Approximate marginal LTCG rate (0–0.20)

marginal_ltcg_rate <- function(tax_year, total_taxable_income, ltcg_amt, filing_status) {
  base_tax <- ltcg_tax(tax_year, total_taxable_income, ltcg_amt, filing_status)
  plus_tax <- ltcg_tax(tax_year, total_taxable_income + 1, ltcg_amt + 1, filing_status)
  rate <- plus_tax - base_tax
  max(0, min(0.20, rate))
}

#' Run DAF + conversion grid and compute avoided taxes
#' @param baseline_inputs Baseline inputs list
#' @param conv_seq Sequence of Roth conversion amounts
#' @param daf_cash_seq Sequence of DAF cash gifts
#' @param daf_stock_fmv_seq Sequence of DAF appreciated stock FMV gifts
#' @param daf_stock_basis Basis for donated stock (constant across grid)
#' @param filing_status Filing status code
#' @param age_primary Age of primary taxpayer
#' @param age_spouse Age of spouse
#' @param tax_year Integer tax year
#' @return Tibble with grid results and avoided tax components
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
      avoided_niit = dplyr::if_else(magi > niit_thr, 0.038 * min(embedded_gain, magi - niit_thr), 0),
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

#' Heatmap of incremental tax vs baseline for DAF offsets
#' @param daf_results Tibble returned from `run_daf_conversion_grid`
#' @return ggplot object
plot_daf_offset_heatmap <- function(daf_results) {
  df <- daf_results %>% dplyr::filter(roth_conversion > 0)
  ggplot2::ggplot(df, ggplot2::aes(x = roth_conversion/1000, y = daf_stock_fmv/1000, fill = incremental_tax_vs_baseline)) +
    ggplot2::geom_tile() +
    ggplot2::scale_fill_viridis_c(option = "C", name = "Incremental tax ($)") +
    ggplot2::labs(x = "Roth conversion (thousands)", y = "DAF appreciated stock FMV (thousands)", title = "DAF offsets conversion: incremental tax heatmap")
}
