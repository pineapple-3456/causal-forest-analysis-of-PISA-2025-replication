## Organize the forest objects for one science PV into inspectable research tables.
## Full-sample results and the held-out-school ranking evaluation are reported
## separately so that the two samples are not conflated.

suppressPackageStartupMessages({
  library(dplyr)
  library(grf)
})

source("R/00_config.R")

weighted_quantile <- function(x, w, probabilities) {
  # CATE and propensity score quantiles use final student weights, consistent with
  # the weighted population descriptions.
  order_index <- order(x)
  x <- x[order_index]
  w <- w[order_index]
  cumulative_weight <- cumsum(w) / sum(w)
  sapply(probabilities, function(p) x[which(cumulative_weight >= p)[1]])
}

analysis_object <- readRDS(analysis_data_path)
analysis_data <- analysis_object$data
prepared_sample <- readRDS(prepared_sample_path)
forest_predictions <- readRDS(forest_predictions_path)
student_cate <- readRDS(student_cate_path)
train_index <- prepared_sample$training_rows
test_index <- !train_index
weights <- analysis_data[[weight_column]]
full_n <- nrow(analysis_data)
full_schools <- dplyr::n_distinct(analysis_data[[school_id_column]])
test_n <- sum(test_index)
test_schools <- dplyr::n_distinct(analysis_data[[school_id_column]][test_index])
full_forest <- readRDS(full_forest_path)

# The full-sample forest provides the average treatment effect (ATE) and calibration
# tests. Single-PV standard errors follow the GRF student-weight and school-cluster
# specification.
ate_fit <- average_treatment_effect(full_forest)
ate <- data.frame(
  estimate = unname(ate_fit[["estimate"]]),
  std_error = unname(ate_fit[["std.err"]]),
  p_value = 2 * pnorm(-abs(ate_fit[["estimate"]] / ate_fit[["std.err"]])),
  n_students = full_n,
  n_schools = full_schools
)
calibration_fit <- test_calibration(full_forest)
calibration <- data.frame(
  term = rownames(calibration_fit),
  estimate = unname(calibration_fit[, "Estimate"]),
  std_error = unname(calibration_fit[, "Std. Error"]),
  p_one_sided = unname(calibration_fit[, "Pr(>t)"]),
  n_students = full_n,
  n_schools = full_schools
)

# The best linear projection (BLP) includes all 21 covariates simultaneously, so it is
# estimated among students with observed values on all variables. The forest itself
# uses the larger sample with missing values; the BLP table reports its own student and
# school counts. Coefficients for numeric variables correspond to a one weighted
# standard deviation change; categorical coefficients correspond to differences relative
# to the reference category. The two-sided tests of the 21 covariates form one test
# family and use Bonferroni correction; the intercept is reported separately.
blp_matrix <- prepared_sample$full_X
for (variable in centered_covariate_columns) {
  x <- blp_matrix[, variable]
  center <- weighted.mean(x, weights, na.rm = TRUE)
  scale <- sqrt(weighted.mean((x - center)^2, weights, na.rm = TRUE))
  blp_matrix[, variable] <- (x - center) / scale
}
blp_complete <- complete.cases(blp_matrix)
blp_fit <- best_linear_projection(
  full_forest,
  A = blp_matrix,
  subset = blp_complete,
  vcov.type = "HC3"
)
blp <- data.frame(
  term = rownames(blp_fit),
  estimate = unname(blp_fit[, "Estimate"]),
  std_error = unname(blp_fit[, "Std. Error"]),
  p_value = unname(blp_fit[, "Pr(>|t|)"]),
  n_students = sum(blp_complete),
  n_schools = dplyr::n_distinct(analysis_data[[school_id_column]][blp_complete])
)
blp_terms <- match(covariate_columns, blp$term)
blp$p_bonferroni <- NA_real_
blp$p_bonferroni[blp_terms] <- p.adjust(blp$p_value[blp_terms], method = "bonferroni")

# Split importance is normalized to sum to 1, representing each covariate's relative
# contribution to forest splits.
relative_importance <- as.numeric(variable_importance(full_forest))
relative_importance <- relative_importance / sum(relative_importance)
importance <- data.frame(
  variable = covariate_columns,
  label = unname(covariate_labels[covariate_columns]),
  importance = relative_importance,
  n_students = full_n,
  n_schools = full_schools
) %>% arrange(desc(importance)) %>% mutate(rank = row_number())

rm(blp_fit, full_forest)
gc()
evaluation_forest <- readRDS(evaluation_forest_path)

# AUTOC/TOC evaluate the training-school priority scores in the test-school forest.
# q is the proportion of students included after ranking by that score; the number of
# bootstrap repetitions is fixed in the configuration file.
set.seed(42)
rate_fit <- rank_average_treatment_effect(
  evaluation_forest,
  priorities = forest_predictions$test_priority,
  target = "AUTOC",
  q = toc_q,
  R = rate_bootstrap_repetitions
)
autoc <- data.frame(
  estimate = unname(rate_fit$estimate),
  std_error = unname(rate_fit$std.err),
  p_value = 2 * pnorm(-abs(rate_fit$estimate / rate_fit$std.err)),
  n_students = test_n,
  n_schools = test_schools
)
toc <- transform(
  as.data.frame(rate_fit$TOC),
  q = q,
  estimate = estimate,
  std_error = std.err
)[c("q", "estimate", "std_error")]
toc$p_value <- ifelse(toc$q < 1, 2 * pnorm(-abs(toc$estimate / toc$std_error)), NA_real_)
toc$n_students <- test_n
toc$n_schools <- test_schools
rm(evaluation_forest)
gc()

# The coverage table reports the nonmissing count for each prespecified covariate;
# variables are not dropped on the basis of this table.
coverage <- data.frame(
  variable = covariate_columns,
  label = unname(covariate_labels[covariate_columns]),
  n_students = full_n,
  n_schools = full_schools,
  nonmissing_n = sapply(analysis_data[covariate_columns], function(x) sum(!is.na(x))),
  coverage = sapply(analysis_data[covariate_columns], function(x) mean(!is.na(x)))
)

# Report the weighted mean, standard deviation, and prespecified quantiles of the
# full-sample predicted effects.
cate_probabilities <- c(0.01, 0.05, 0.25, 0.50, 0.75, 0.95, 0.99)
cate_mean <- weighted.mean(student_cate$cate, student_cate$W_FSTUWT)
cate_summary <- data.frame(
  statistic = c("weighted_mean", "weighted_sd", paste0("p", cate_probabilities * 100)),
  n_students = full_n,
  n_schools = full_schools,
  value = c(
    cate_mean,
    sqrt(weighted.mean((student_cate$cate - cate_mean)^2, student_cate$W_FSTUWT)),
    weighted_quantile(student_cate$cate, student_cate$W_FSTUWT, cate_probabilities)
  )
)

# Propensity scores are listed for the overall sample and the two treatment groups to
# check the overlap between groups.
propensity_probabilities <- c(0.01, 0.05, 0.50, 0.95, 0.99)
propensity_groups <- list(all = rep(TRUE, full_n), W_0 = analysis_data$W == 0, W_1 = analysis_data$W == 1)
propensity_overlap <- bind_rows(lapply(names(propensity_groups), function(group) {
  keep <- propensity_groups[[group]]
  data.frame(
    group = group,
    n_students = sum(keep),
    n_schools = dplyr::n_distinct(analysis_data[[school_id_column]][keep]),
    statistic = paste0("p", propensity_probabilities * 100),
    value = weighted_quantile(forest_predictions$full_W_hat[keep], weights[keep], propensity_probabilities)
  )
}))

# The sample flow reports school matching, the training/test split, and the BLP
# complete-case sample sizes.
sample_summary <- data.frame(
  metric = c(
    "analysis_students", "analysis_schools", "analysis_countries",
    "training_students", "test_students", "training_schools", "test_schools",
    "eligible_students_before_school_match", "dropped_for_missing_school_questionnaire",
    "blp_complete_students", "blp_complete_schools"
  ),
  value = c(
    nrow(analysis_data),
    dplyr::n_distinct(analysis_data[[school_id_column]]),
    dplyr::n_distinct(analysis_data[[country_column]]),
    sum(train_index), sum(test_index),
    dplyr::n_distinct(analysis_data[[school_id_column]][train_index]),
    dplyr::n_distinct(analysis_data[[school_id_column]][test_index]),
    analysis_object$extraction$eligible_student_n,
    analysis_object$extraction$dropped_for_missing_school_questionnaire,
    sum(blp_complete),
    dplyr::n_distinct(analysis_data[[school_id_column]][blp_complete])
  )
)
treatment_group_summary <- analysis_data %>%
  group_by(W) %>%
  summarise(
    students = n(),
    weighted_students = sum(.data[[weight_column]]),
    outcome = outcome_column,
    weighted_outcome_mean = weighted.mean(.data[[outcome_column]], .data[[weight_column]]),
    .groups = "drop"
  )

# Each PV saves RDS and CSV files with the same structure; pooling follows after all
# ten PVs are complete.
results <- list(
  sample_summary = sample_summary,
  treatment_group_summary = treatment_group_summary,
  covariate_coverage = coverage,
  ate = ate,
  calibration = calibration,
  propensity_overlap = propensity_overlap,
  blp = blp,
  cate_summary = cate_summary,
  variable_importance = importance,
  autoc = autoc,
  toc = toc
)
dir.create(pv_result_dir, recursive = TRUE, showWarnings = FALSE)
saveRDS(results, results_path)
for (name in names(results)) {
  write.csv(results[[name]], file.path(pv_result_dir, paste0(name, ".csv")), row.names = FALSE)
}
