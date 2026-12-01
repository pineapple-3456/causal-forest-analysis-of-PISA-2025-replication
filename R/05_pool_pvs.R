## Rubin pooling and descriptive statistics across the ten science PVs.
suppressPackageStartupMessages(library(dplyr))
source("R/00_config.R")
pv_dirs <- file.path(artifact_dir, plausible_value_columns)
results <- lapply(file.path(pv_dirs, "results.rds"), readRDS)
pool_artifact_dir <- file.path(artifact_dir, "pooled")
pool_result_dir <- file.path(result_dir, "pooled")

# Rubin's total variance equals the mean within-PV variance plus (1 + 1/m) times the
# between-PV variance. Confidence intervals and two-sided p-values use the corresponding
# t degrees of freedom.
pool_estimates <- function(tables, groups = character()) {
  bind_rows(tables) %>%
    group_by(across(all_of(groups))) %>%
    summarise(
      m = n(),
      within_variance = mean(std_error^2),
      between_variance = var(estimate),
      estimate = mean(estimate),
      n_students = first(n_students),
      n_schools = first(n_schools),
      .groups = "drop"
    ) %>%
    mutate(
      total_variance = within_variance + (1 + 1 / m) * between_variance,
      std_error = sqrt(total_variance),
      df = ifelse(between_variance == 0, Inf,
                  (m - 1) * (1 + within_variance / ((1 + 1 / m) * between_variance))^2),
      confidence_low = estimate - qt(0.975, df) * std_error,
      confidence_high = estimate + qt(0.975, df) * std_error,
      p_value = 2 * pt(-abs(estimate / std_error), df),
      pv_sd = sqrt(between_variance)
    )
}

# For quantities without a single-PV standard error, report the cross-PV mean,
# standard deviation, and full range.
describe_estimates <- function(tables, groups, value) {
  bind_rows(tables) %>%
    group_by(across(all_of(groups))) %>%
    summarise(
      pv_mean = mean(.data[[value]]), pv_sd = sd(.data[[value]]),
      pv_min = min(.data[[value]]), pv_max = max(.data[[value]]),
      m = n(), .groups = "drop"
    )
}

# The 21 BLP covariates are first pooled by Rubin's rules, then the two-sided p-values
# are Bonferroni-corrected. The intercept is reported separately; the corrected p-value
# for a covariate is 21 times the raw p-value, capped at 1.
blp <- pool_estimates(lapply(results, function(x) x$blp), "term")
blp_terms <- match(covariate_columns, blp$term)
blp$p_bonferroni <- NA_real_
blp$p_bonferroni[blp_terms] <- p.adjust(blp$p_value[blp_terms], method = "bonferroni")

pooled <- list(
  ate = pool_estimates(lapply(results, function(x) x$ate)),
  autoc = pool_estimates(lapply(results, function(x) x$autoc)),
  calibration = pool_estimates(lapply(results, function(x) x$calibration), "term"),
  blp = blp,
  toc = pool_estimates(lapply(results, function(x) filter(x$toc, q < 1)), "q"),
  toc_q1_reference = filter(results[[1]]$toc, q == 1),
  sample_summary = results[[1]]$sample_summary,
  covariate_coverage = results[[1]]$covariate_coverage,
  propensity_overlap = results[[1]]$propensity_overlap,
  variable_importance = describe_estimates(lapply(results, function(x) x$variable_importance),
                                           "variable", "importance"),
  cate_summary = describe_estimates(lapply(results, function(x) x$cate_summary), "statistic", "value"),
  treatment_group_summary = describe_estimates(lapply(results, function(x) x$treatment_group_summary),
                                               "W", "weighted_outcome_mean")
)
# The calibration test's one-sided p-value tests whether the coefficient is greater than 0.
pooled$calibration$p_value <- with(pooled$calibration, pt(-estimate / std_error, df))

dir.create(pool_artifact_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(pool_result_dir, recursive = TRUE, showWarnings = FALSE)
saveRDS(pooled, file.path(pool_artifact_dir, "rubin_pooled_results.rds"))
for (table_name in names(pooled)) {
  write.csv(pooled[[table_name]], file.path(pool_result_dir, paste0(table_name, ".csv")), row.names = FALSE)
}
writeLines(c(
  "Estimates with single-PV standard errors are pooled across the ten science plausible values using Rubin's rules.",
  "Total variance = mean within-PV variance + (1 + 1/m) * between-PV variance.",
  "Confidence intervals and two-sided p-values use the corresponding t degrees of freedom. Calibration p-values are one-sided tests that the coefficient is greater than 0.",
  "The 21 BLP covariates form one test family; pooled two-sided p-values use Bonferroni correction, and the intercept is reported separately.",
  "In the BLP table, p_value is the raw p-value and p_bonferroni is the corrected p-value; confidence intervals are itemwise 95% intervals.",
  "CATE distributions, treatment-group means, and variable importance report cross-PV descriptive statistics.",
  "Single-PV standard errors correspond to the GRF variance estimates with final student weights and school clustering."
), file.path(pool_result_dir, "README.txt"))
