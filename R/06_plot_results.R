## Generate all figures from the ten PV student effect predictions and pooled results.
## Figure 1 is the weighted distribution of the ten-PV mean predictions; Figure 2 is the
## pooled TOC with intervals; Figure 3 is CATE by the BLP-significant covariates; and
## Figure S1 is the propensity score distribution. Figures use Helvetica sans-serif,
## a blank background, and grayscale, following APA 7th edition.

suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
  library(patchwork)
})
source("R/00_config.R")

pooled_dir <- file.path(result_dir, "pooled")
figure_dir <- file.path(pooled_dir, "figures")
dir.create(figure_dir, recursive = TRUE, showWarnings = FALSE)

# APA requires 8-14 pt sans-serif text in figures; elements without this requirement
# keep ggplot2 defaults, with thinner axis lines and ticks to lighten the display.
figure_style <- theme_classic(base_family = "Helvetica") +
  theme(axis.line = element_line(linewidth = 0.4),
        axis.ticks = element_line(linewidth = 0.4))

# Single-panel figures are 7 x 4.5 inches; the 2 x 2 panel figure uses a larger canvas.
save_figure <- function(plot, file, width = 7, height = 4.5) {
  ggsave(file.path(figure_dir, file), plot, device = grDevices::pdf,
         family = "Helvetica", useDingbats = FALSE, width = width, height = height, bg = "white")
}

weighted_quantile <- function(x, w, probabilities) {
  order_index <- order(x)
  x <- x[order_index]
  w <- w[order_index]
  cumulative_weight <- cumsum(w) / sum(w)
  sapply(probabilities, function(p) x[which(cumulative_weight >= p)[1]])
}

# Student effects for the ten PVs are aligned by student ID and averaged; the
# distribution is then described with final student weights.
student <- readRDS(file.path(artifact_dir, plausible_value_columns[1], "student_cate.rds"))
mean_cate <- rowMeans(sapply(plausible_value_columns, function(pv)
  readRDS(file.path(artifact_dir, pv, "student_cate.rds"))$cate))
weights <- student$W_FSTUWT
average <- weighted.mean(mean_cate, weights)
probabilities <- c(0.01, 0.05, 0.25, 0.50, 0.75, 0.95, 0.99)
cate_summary <- data.frame(
  statistic = c("weighted_mean", "weighted_sd", paste0("p", probabilities * 100),
                "weighted_fraction_positive", "min", "max"),
  value = c(average, sqrt(weighted.mean((mean_cate - average)^2, weights)),
            weighted_quantile(mean_cate, weights, probabilities),
            weighted.mean(mean_cate > 0, weights), min(mean_cate), max(mean_cate)),
  n_students = length(mean_cate)
)
write.csv(cate_summary, file.path(pooled_dir, "student_mean_cate_summary.csv"), row.names = FALSE)

# Figure 1 zooms the x-axis to the range containing the central 99.8% of weight;
# densities are still computed on all students.
pooled_ate <- read.csv(file.path(pooled_dir, "ate.csv"))$estimate
central_limits <- weighted_quantile(mean_cate, weights, c(0.001, 0.999))
figure1 <- ggplot(data.frame(cate = mean_cate, weight = weights), aes(cate, weight = weight)) +
  geom_histogram(aes(y = after_stat(density)), binwidth = 4,
                 fill = "grey90", colour = "grey40", linewidth = 0.2) +
  geom_vline(xintercept = pooled_ate, linetype = "dashed", colour = "grey40") +
  annotate("text", x = pooled_ate, y = Inf, label = sprintf("ATE = %.2f", pooled_ate),
           hjust = -0.1, vjust = 1.5) +
  coord_cartesian(xlim = central_limits) +
  labs(x = "Predicted CATE (science achievement points)", y = "Density") +
  figure_style
save_figure(figure1, "figure1_cate_distribution.pdf")

# At q = 1, TOC = 0 by definition when all students are included; other q values use
# Rubin-pooled intervals.
toc <- read.csv(file.path(pooled_dir, "toc.csv"))
toc <- rbind(toc[c("q", "estimate", "confidence_low", "confidence_high")],
             data.frame(q = 1, estimate = 0, confidence_low = 0, confidence_high = 0))
figure2 <- ggplot(toc, aes(q, estimate)) +
  geom_ribbon(aes(ymin = confidence_low, ymax = confidence_high), fill = "grey90") +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey50") +
  geom_line(linewidth = 0.6) +
  geom_point(size = 1.8) +
  scale_x_continuous(breaks = seq(0.1, 1, 0.1), labels = function(x) paste0(round(100 * x), "%")) +
  labs(x = "Proportion prioritized by training-sample ranking (q)",
       y = "Top-ranked group ATE minus overall ATE") +
  figure_style
save_figure(figure2, "figure2_toc.pdf")

# Figure 3 describes the relationship between significant covariates and predicted CATE
# in the BLP complete-case sample. Continuous variables use the same within-country
# centering and weighted standard deviation units as the BLP and are grouped by weighted
# quartiles; categorical variables are grouped by 0/1. The ten PVs use the same students
# and the same groups.
blp <- read.csv(file.path(pooled_dir, "blp.csv"))
significant_covariates <- blp$term[!is.na(blp$p_bonferroni) & blp$p_bonferroni < 0.05]
analysis_data <- readRDS(analysis_data_path)$data
analysis_order <- match(student$student_id, analysis_data$student_id)
covariates <- readRDS(prepared_sample_path)$full_X[analysis_order, ]
blp_complete <- complete.cases(covariates)
for (variable in intersect(significant_covariates, centered_covariate_columns)) {
  x <- covariates[, variable]
  center <- weighted.mean(x, weights, na.rm = TRUE)
  covariates[, variable] <- (x - center) / sqrt(weighted.mean((x - center)^2, weights, na.rm = TRUE))
}

w <- weights[blp_complete]
school <- student$school_id[blp_complete]
covariate_groups <- lapply(significant_covariates, function(variable) {
  x <- covariates[blp_complete, variable]
  if (variable %in% categorical_covariate_columns) x else
    cut(x, c(-Inf, unique(weighted_quantile(x, w, c(0.25, 0.50, 0.75))), Inf), labels = FALSE)
})
names(covariate_groups) <- significant_covariates

# The group characteristics table records group sizes, school counts, and covariate
# ranges for the figure data.
group_characteristics <- bind_rows(lapply(significant_covariates, function(variable) {
  group <- covariate_groups[[variable]]
  x <- covariates[blp_complete, variable]
  bind_rows(lapply(sort(unique(group)), function(level) {
    keep <- group == level
    data.frame(variable = variable, label = covariate_labels[[variable]], group = level,
               n_students = sum(keep), n_schools = length(unique(school[keep])),
               sum_weights = sum(w[keep]), covariate_min = min(x[keep]),
               covariate_max = max(x[keep]), mean_covariate = weighted.mean(x[keep], w[keep]))
  }))
}))

# For each PV, the point estimate is the weighted mean predicted CATE within group.
# Sum weighted residuals by school; the school-clustered variance is G/(G-1) times the
# sum of squared school residuals divided by squared total weight. These intervals
# describe group means conditional on the fitted forest; between-PV variation is pooled
# by Rubin's rules.
pv_group_estimates <- bind_rows(lapply(plausible_value_columns, function(pv) {
  current <- readRDS(file.path(artifact_dir, pv, "student_cate.rds"))
  cate <- current$cate[match(student$student_id, current$student_id)][blp_complete]
  bind_rows(lapply(significant_covariates, function(variable) {
    group <- covariate_groups[[variable]]
    bind_rows(lapply(sort(unique(group)), function(level) {
      keep <- group == level
      estimate <- weighted.mean(cate[keep], w[keep])
      school_scores <- rowsum(w[keep] * (cate[keep] - estimate), school[keep], reorder = FALSE)
      n_schools <- nrow(school_scores)
      data.frame(outcome = pv, variable = variable, group = level, estimate = estimate,
                 std_error = sqrt(n_schools / (n_schools - 1) * sum(school_scores^2) / sum(w[keep])^2))
    }))
  }))
}))
write.csv(pv_group_estimates, file.path(pooled_dir, "cate_by_covariate_pv.csv"), row.names = FALSE)

cate_by_covariate <- pv_group_estimates %>%
  group_by(variable, group) %>%
  summarise(m = n(), mean_cate = mean(estimate),
            within_variance = mean(std_error^2), between_variance = var(estimate),
            .groups = "drop") %>%
  mutate(
    total_variance = within_variance + (1 + 1 / m) * between_variance,
    std_error = sqrt(total_variance),
    df = ifelse(between_variance == 0, Inf,
                (m - 1) * (1 + within_variance / ((1 + 1 / m) * between_variance))^2),
    confidence_low = mean_cate - qt(0.975, df) * std_error,
    confidence_high = mean_cate + qt(0.975, df) * std_error
  ) %>%
  left_join(group_characteristics, by = c("variable", "group"))
write.csv(cate_by_covariate, file.path(pooled_dir, "cate_by_covariate.csv"), row.names = FALSE)

cate_limits <- range(cate_by_covariate[c("confidence_low", "confidence_high")])
category_labels <- list(ST004D01T = c("Female", "Male"),
                        REPEAT = c("No repetition", "Repeated"),
                        SC212Q02JA = c("Not available", "Available"),
                        SC401Q01DA = c("Not provided", "Provided"))
# Each panel uses a discrete x-axis for groups: four quartiles or two categories are
# spaced evenly so that categorical points are not pushed to the panel edges.
covariate_plots <- lapply(seq_along(significant_covariates), function(i) {
  variable <- significant_covariates[i]
  panel_data <- cate_by_covariate[cate_by_covariate$variable == variable, ]
  levels <- sort(unique(panel_data$group))
  labels <- if (variable %in% categorical_covariate_columns) category_labels[[variable]] else
    paste0("Q", levels)
  panel_data$level <- factor(panel_data$group, levels = levels, labels = labels)
  p <- ggplot(panel_data, aes(level, mean_cate)) +
    geom_pointrange(aes(ymin = confidence_low, ymax = confidence_high), linewidth = 0.5, size = 0.4) +
    scale_y_continuous(limits = cate_limits) +
    labs(title = covariate_labels[[variable]], x = NULL,
         y = if (i %% 2 == 1) "Mean predicted CATE" else NULL) +
    figure_style
  # With two categories, add horizontal padding so that the points sit near the middle
  # of the panel rather than at its edges.
  if (variable %in% categorical_covariate_columns)
    p + scale_x_discrete(expand = expansion(add = 1.2)) else p
})
figure3 <- wrap_plots(covariate_plots, ncol = 2)
save_figure(figure3, "figure3_cate_by_covariate.pdf", 8, 6.5)

# The treatment model uses only covariates and country indicators and is unrelated to
# science achievement, so all ten PVs give the same propensity score. Show weighted
# densities by treatment status, normalized within each group, with the legend at the top.
propensity <- data.frame(
  score = readRDS(file.path(artifact_dir, plausible_value_columns[1],
                            "forest_predictions.rds"))$full_W_hat[analysis_order],
  weight = weights,
  group = factor(ifelse(analysis_data$W[analysis_order] == 1, "Growth mindset", "Fixed mindset"),
                 levels = c("Fixed mindset", "Growth mindset"))
)
figure_s1 <- ggplot(propensity, aes(score, weight = weight, fill = group)) +
  geom_histogram(aes(y = after_stat(density)), position = "identity",
                 binwidth = 0.02, alpha = 0.65, colour = "grey40", linewidth = 0.2) +
  geom_vline(xintercept = weighted.mean(propensity$score, weights),
             linetype = "dashed", colour = "grey40") +
  scale_fill_grey(start = 0.40, end = 0.85) +
  coord_cartesian(xlim = c(0.18, 0.92)) +
  labs(x = "Estimated propensity score Pr(growth mindset)", y = "Density", fill = NULL) +
  figure_style +
  theme(legend.position = "top")
save_figure(figure_s1, "figureS1_propensity_distribution.pdf", 7, 5)

message("Figures saved in ", figure_dir)
