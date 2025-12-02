library(here) # for here::here()

#' Export multi-year simulation results
#'
#' Convenience helper to save a complete `simulate_multi_year()` result
#' to a CSV file in the "results/" directory for offline analysis.
#' Returns the input data frame (invisibly) so it can be piped or assigned.
#'
#' @param sim_df A data frame/tibble returned by `simulate_multi_year()`
#' @param filename Filename to write in results/ directory (e.g., "sim_results.csv").
#'   If NULL, auto-generates timestamped filename.
#' @return The `sim_df` as a tibble (invisibly)
#' @examples
#' # df <- simulate_multi_year(...)
#' # export_multi_year(df, filename = "moderate_conversions.csv")
#' # export_multi_year(df)  # auto-timestamped
#' @export
export_multi_year <- function(sim_df, filename = NULL) {
  if (!is.data.frame(sim_df)) stop("sim_df must be a data frame/tibble")
  out <- tibble::as_tibble(sim_df)
  
  # Auto-generate timestamped filename if not provided
  if (is.null(filename)) {
    filename <- paste0("sim_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".csv")
  }
  
  # Ensure results directory exists
  results_dir <- here::here("results")
  dir.create(results_dir, showWarnings = FALSE, recursive = TRUE)
  
  # Write CSV
  out_path <- file.path(results_dir, filename)
  utils::write.csv(out, file = out_path, row.names = FALSE)
  message("Exported to: ", out_path)
  
  invisible(out)
}
