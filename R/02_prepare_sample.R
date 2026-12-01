## Categorical coding, school split, and within-country centering shared by the ten science PVs.
suppressPackageStartupMessages(library(dplyr))
source("R/00_config.R")
analysis_data <- readRDS(analysis_data_path)$data

# Gender is coded 0 for female and 1 for male; grade repetition is coded 0 for never
# repeated and 1 for repeated at least once. School homework help and extra science
# lessons are coded 0 when not available and 1 when available.
X <- as.matrix(analysis_data[covariate_columns])
X[, "ST004D01T"] <- as.numeric(analysis_data$ST004D01T == 2)
X[, "REPEAT"] <- analysis_data$REPEAT
X[, "SC212Q02JA"] <- as.numeric(analysis_data$SC212Q02JA == 1)
X[, "SC401Q01DA"] <- as.numeric(analysis_data$SC401Q01DA == 1)

# Within each country, randomly assign 70% of schools to training. Students in the
# same school are assigned to the same group.
set.seed(42)
training_schools <- character()
for (country in sort(unique(analysis_data$country))) {
  schools <- sort(unique(analysis_data$school_id[analysis_data$country == country]))
  selected_schools <- sample(schools, floor(training_fraction * length(schools)))
  training_schools <- c(training_schools, selected_schools)
}
training_rows <- analysis_data$school_id %in% training_schools

# The full sample uses full-sample country means. The training and test parts share
# training-sample country means. Student variables are averaged with final student
# weights; school variables are averaged over distinct schools with equal weight.
reference_samples <- list(full = analysis_data, training = analysis_data[training_rows, ])
centered_matrices <- list()
country_centers <- list()
for (reference in names(reference_samples)) {
  reference_data <- reference_samples[[reference]]
  student_means <- reference_data %>%
    group_by(country) %>%
    summarise(across(all_of(student_centered_covariate_columns),
                     ~ weighted.mean(.x, W_FSTUWT, na.rm = TRUE)), .groups = "drop")
  school_means <- reference_data %>%
    distinct(school_id, .keep_all = TRUE) %>%
    group_by(country) %>%
    summarise(across(all_of(school_centered_covariate_columns),
                     ~ mean(.x, na.rm = TRUE)), .groups = "drop")
  centers <- left_join(student_means, school_means, by = "country")
  centers[is.na(centers)] <- NA
  country_rows <- match(analysis_data$country, centers$country)
  centered_X <- X
  for (variable in centered_covariate_columns) {
    centered_X[, variable] <- X[, variable] - centers[[variable]][country_rows]
  }
  centered_matrices[[reference]] <- centered_X
  country_centers[[reference]] <- centers
}

prepared_sample <- list(
  full_X = centered_matrices$full,
  training_reference_X = centered_matrices$training,
  training_rows = training_rows,
  full_centers = country_centers$full,
  training_centers = country_centers$training
)
saveRDS(prepared_sample, prepared_sample_path)
