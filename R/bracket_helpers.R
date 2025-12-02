#' Get Federal Ordinary Income Bracket Breakpoints
#'
#' Returns the bracket edges (not the rates) for federal ordinary income tax
#' for a given tax year and filing status. Useful for annotating plots with
#' threshold lines showing where marginal rates change.
#'
#' @param tax_year Integer tax year (e.g., 2025)
#' @param filing_status Character: "SINGLE", "MFJ", "MFS", "HOH"
#'
#' @return Named numeric vector of bracket lower bounds (in dollars).
#'   Names indicate the marginal rate that applies above that threshold.
#'   First bracket is always 0 (start of 10% bracket for MFJ/SINGLE).
#'
#' @examples
#' get_bracket_breakpoints(2025, "MFJ")
#' # Returns: c("10%" = 0, "12%" = 23850, "22%" = 96950, ...)
#'
#' @export
get_bracket_breakpoints <- function(tax_year, filing_status) {
  # Tax logic: Bracket thresholds define marginal rate transitions.
  # Planning use: Visualize where conversions push into higher brackets.
  
  filing_status <- normalize_filing_status(filing_status)
  tables <- get_tax_tables(tax_year)
  brackets <- tables$ordinary_brackets[[filing_status]]
  
  if (is.null(brackets)) {
    stop("No ordinary income brackets found for filing_status = ", filing_status, 
         " in year ", tax_year)
  }
  
  # Brackets are stored as data frame: lower, upper, rate
  # Extract lower bounds and label with rates
  thresholds <- setNames(brackets$lower, paste0(brackets$rate * 100, "%"))
  return(thresholds)
}


#' Get IRMAA Cliff Thresholds
#'
#' Returns the MAGI thresholds where IRMAA surcharge tiers change for a given
#' tax year and filing status. Each threshold represents a "cliff" where an
#' additional dollar of MAGI triggers a discrete jump in annual Medicare premiums.
#'
#' IRMAA MAGI = AGI + tax-exempt interest (not the same as NIIT MAGI).
#'
#' @param tax_year Integer tax year (e.g., 2025)
#' @param filing_status Character: "SINGLE", "MFJ", "MFS", "HOH"
#'   (Note: IRMAA tables typically only distinguish SINGLE vs MFJ; others may map or error)
#'
#' @return Data frame with columns:
#'   \describe{
#'     \item{magi_lower}{MAGI threshold (lower bound of tier)}
#'     \item{magi_upper}{MAGI upper bound (Inf for top tier)}
#'     \item{part_b_monthly}{Part B monthly premium (includes base + surcharge)}
#'     \item{part_d_monthly}{Part D monthly surcharge}
#'     \item{annual_cost}{Total annual IRMAA cost (12 * (Part B + Part D))}
#'   }
#'
#' @examples
#' get_irmaa_cliffs(2025, "MFJ")
#' # Returns tiers: 0-206000, 206000-258000, 258000-322000, etc.
#'
#' @export
get_irmaa_cliffs <- function(tax_year, filing_status) {
  # Tax logic: IRMAA surcharges are stepped based on MAGI (AGI + tax-exempt interest).
  # Planning use: Show conversion amounts that trigger premium jumps.
  
  filing_status <- normalize_filing_status(filing_status)
  
  # IRMAA tables accessed via year-specific functions (e.g., irmaa_base_table_2025)
  # Currently only 2025 implemented; extend as needed
  if (tax_year == 2025) {
    irmaa_table <- irmaa_base_table_2025(filing_status)
  } else {
    stop("IRMAA table for tax year ", tax_year, " not implemented. ",
         "Currently only 2025 is available.")
  }
  
  # Rename columns to match expected output format
  irmaa_table <- irmaa_table %>%
    dplyr::rename(
      magi_lower = lower_magi,
      magi_upper = upper_magi,
      annual_cost = annual_surcharge_per_person
    )
  
  # Convert per-person to household (assume 2 beneficiaries for MFJ)
  if (filing_status == "MFJ") {
    irmaa_table$annual_cost <- irmaa_table$annual_cost * 2
  }
  
  return(irmaa_table)
}


#' Get NIIT Threshold
#'
#' Returns the Modified Adjusted Gross Income (MAGI) threshold for the
#' Net Investment Income Tax (3.8% surtax on investment income).
#'
#' NIIT MAGI = AGI + excluded foreign earned income (Form 2555).
#' Typically zero for domestic filers; we use AGI directly.
#'
#' @param tax_year Integer tax year (e.g., 2025)
#' @param filing_status Character: "SINGLE", "MFJ", "MFS", "HOH"
#'
#' @return Numeric MAGI threshold (dollars). Investment income above this
#'   threshold (up to net investment income amount) is subject to 3.8% NIIT.
#'
#' @examples
#' get_niit_threshold(2025, "MFJ")
#' # Returns: 250000 (for MFJ in 2025)
#'
#' @export
get_niit_threshold <- function(tax_year, filing_status) {
  # Tax logic: NIIT applies when MAGI exceeds threshold AND net investment income > 0.
  # Planning use: Visualize where LTCG or other investment income triggers 3.8% surtax.
  
  filing_status <- normalize_filing_status(filing_status)
  tables <- get_tax_tables(tax_year)
  thresholds <- tables$niit_threshold  # Note: niit_threshold not niit_thresholds
  
  threshold <- thresholds[[filing_status]]
  if (is.null(threshold)) {
    stop("No NIIT threshold found for filing_status = ", filing_status, 
         " in year ", tax_year)
  }
  
  return(threshold)
}


#' Annotate Plot with Bracket Thresholds
#'
#' Helper to add vertical lines to a ggplot2 object showing federal ordinary
#' income bracket transitions. Useful for conversion sweep plots.
#'
#' @param p A ggplot2 plot object
#' @param tax_year Integer tax year
#' @param filing_status Character filing status
#' @param color Line color (default: "grey50")
#' @param linetype Line type (default: "dashed")
#' @param label_brackets Logical: add text labels for bracket rates? (default: FALSE)
#'
#' @return Modified ggplot2 object with geom_vline layers added
#'
#' @examples
#' library(ggplot2)
#' p <- ggplot(data.frame(x = 0:200000, y = runif(200001)), aes(x, y)) + geom_line()
#' annotate_brackets(p, 2025, "MFJ")
#'
#' @export
annotate_brackets <- function(p, tax_year, filing_status, 
                              color = "grey50", linetype = "dashed",
                              label_brackets = FALSE) {
  # Investment logic: Overlay bracket edges on effective rate plots to show
  # where marginal rates change due to bracket transitions (vs IRMAA cliffs).
  
  thresholds <- get_bracket_breakpoints(tax_year, filing_status)
  # Skip first threshold (always 0, clutters plot)
  thresholds <- thresholds[-1]
  
  for (i in seq_along(thresholds)) {
    p <- p + ggplot2::geom_vline(xintercept = thresholds[i], 
                                   color = color, linetype = linetype)
    if (label_brackets) {
      # Add small text label above threshold line
      label_text <- names(thresholds)[i]
      p <- p + ggplot2::annotate("text", x = thresholds[i], 
                                  y = Inf, label = label_text, 
                                  vjust = -0.5, hjust = 0, size = 3, color = color)
    }
  }
  
  return(p)
}


#' Annotate Plot with IRMAA Cliffs
#'
#' Helper to add vertical lines to a ggplot2 object showing IRMAA MAGI
#' thresholds where Medicare surcharges jump. Useful for conversion sweep plots.
#'
#' @param p A ggplot2 plot object
#' @param tax_year Integer tax year
#' @param filing_status Character filing status
#' @param color Line color (default: "red")
#' @param linetype Line type (default: "dotted")
#' @param label_cliffs Logical: add text labels for annual surcharge amounts? (default: FALSE)
#'
#' @return Modified ggplot2 object with geom_vline layers added
#'
#' @examples
#' library(ggplot2)
#' p <- ggplot(data.frame(x = 0:400000, y = runif(400001)), aes(x, y)) + geom_line()
#' annotate_irmaa_cliffs(p, 2025, "MFJ", label_cliffs = TRUE)
#'
#' @export
annotate_irmaa_cliffs <- function(p, tax_year, filing_status, 
                                   color = "red", linetype = "dotted",
                                   label_cliffs = FALSE) {
  # Tax logic: IRMAA cliffs are discrete MAGI thresholds; crossing them triggers
  # fixed annual premium increases (not marginal rates, but cliff effects).
  # Planning use: Avoid conversions that push MAGI just over a cliff.
  
  cliffs <- get_irmaa_cliffs(tax_year, filing_status)
  # Skip first row (baseline tier, no cliff)
  if (nrow(cliffs) > 1) {
    cliffs <- cliffs[-1, ]
  }
  
  for (i in seq_len(nrow(cliffs))) {
    threshold <- cliffs$magi_lower[i]
    if (is.finite(threshold)) {
      p <- p + ggplot2::geom_vline(xintercept = threshold, 
                                     color = color, linetype = linetype)
      if (label_cliffs) {
        # Label with annual cost increment
        label_text <- paste0("$", round(cliffs$annual_cost[i]))
        p <- p + ggplot2::annotate("text", x = threshold, 
                                    y = Inf, label = label_text, 
                                    vjust = -0.5, hjust = 1.1, size = 3, color = color)
      }
    }
  }
  
  return(p)
}
