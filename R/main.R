## diabRiskPrediction: binary prediction of reported diabetes status from CDC BRFSS indicators
##
## This file contains the package source code only. All testing and
## installation commands are kept outside the package directory.

#' @importFrom stats predict
#' @import workflows parsnip recipes hardhat xgboost
NULL


#' Predictor columns used by the final Model C workflow
#'
#' Character vector of the 18 features retained by the final XGBoost Model C
#' workflow, in training order. Three original BRFSS columns
#' (`CholCheck`, `AnyHealthcare`, `NoDocbcCost`) are not used by the model but
#' must still be present (filled with 0) when calling the workflow's forge step.
#'
#' @keywords internal
diabetes_features <- function() {
  c(
    "Age", "Sex", "Education", "Income", "BMI",
    "HighBP", "HighChol", "Stroke", "HeartDiseaseorAttack",
    "GenHlth", "MentHlth", "PhysHlth",
    "Smoker", "PhysActivity", "Fruits", "Veggies",
    "HvyAlcoholConsump", "DiffWalk"
  )
}

#' Original BRFSS columns retained but not used by the final model
#'
#' These columns are required by the workflow blueprint during preprocessing
#' (`forge`) but are not predictors; they are filled with 0 if absent.
#'
#' @keywords internal
placeholder_columns <- function() {
  c("CholCheck", "AnyHealthcare", "NoDocbcCost")
}

#' Positive and negative class labels
#'
#' The positive class is reported diagnosed diabetes (original BRFSS label 2);
#' original labels 0 (no diabetes) and 1 (prediabetes) form the negative class.
#'
#' @keywords internal
class_labels <- function() {
  c(positive = "Reported diabetes",
    negative = "No reported diabetes (incl. prediabetes)")
}


#' Load the bundled pre-trained diabetes workflow
#'
#' Read the fitted tidymodels workflow (final XGBoost Model C) stored in
#' `inst/extdata/diabetes_fit.rds`. This is the fitted model deployed in the
#' companion Shiny application. Note that loading the workflow does not apply
#' any classification threshold: probability and threshold-based class labels
#' are produced by [predict_diabetes()].
#'
#' @return A fitted tidymodels `workflow` object. Its prediction returns
#'   positive-class probabilities; class assignment is performed separately by
#'   [predict_diabetes()] using the bundled threshold.
#' @export
#'
#' @examples
#' model <- load_diabetes_model()
load_diabetes_model <- function() {
  rds_path <- system.file("extdata", "diabetes_fit.rds",
                          package = "diabRiskPrediction")
  if (!file.exists(rds_path)) {
    stop("Bundled model file 'diabetes_fit.rds' is missing from the package.")
  }
  readRDS(rds_path)
}


#' Load the bundled classification threshold
#'
#' Read the decision threshold stored in `inst/extdata/best_threshold.rds`,
#' selected by maximising pooled out-of-fold F1 (0.235) on the training data.
#'
#' @return Numeric threshold in `[0, 1]`.
#' @keywords internal
load_threshold <- function() {
  rds_path <- system.file("extdata", "best_threshold.rds",
                          package = "diabRiskPrediction")
  if (!file.exists(rds_path)) {
    stop("Bundled threshold file 'best_threshold.rds' is missing from the package.")
  }
  threshold <- readRDS(rds_path)
  if (!is.numeric(threshold) || length(threshold) != 1L ||
      !is.finite(threshold) || threshold < 0 || threshold > 1) {
    stop("Bundled threshold must be a single numeric value in [0, 1].")
  }
  as.numeric(threshold)
}


#' Predict reported diabetes status from a feature table
#'
#' Apply the bundled final XGBoost Model C workflow to a data frame of BRFSS
#' health indicators. The positive class corresponds to reported diagnosed
#' diabetes (original BRFSS label 2); no-diabetes and prediabetes records are
#' the negative class. Predictions use the F1-maximising cutoff (0.235), not the
#' default 0.5.
#'
#' The function can be called either as `predict_diabetes(model, feature_df)`
#' or, using the default bundled model, as `predict_diabetes(feature_df)`
#' or `predict_diabetes(feature_df = feature_df)`.
#'
#' @param model A fitted tidymodels workflow loaded via
#'   `load_diabetes_model()`. If omitted, the bundled workflow is loaded
#'   automatically.
#' @param feature_df A data frame containing the 18 predictor columns listed in
#'   the package documentation. Values must be numeric survey codes in their
#'   valid ranges (see the feature table in the README). The three placeholder
#'   columns may be omitted; they are filled with 0 automatically. Missing
#'   or non-finite values are not permitted in the required predictors.
#'   Binary codes must be 0 or 1; Age 1–13, Education 1–6, Income 1–8,
#'   GenHlth 1–5, and MentHlth and PhysHlth 0–30 (integer codes).
#'   BMI must be positive. Duplicate names and existing prediction output
#'   columns are rejected.
#' @param positive_threshold Numeric cutoff on the predicted positive-class
#'   probability in `[0, 1]`. Defaults to the bundled F1-maximising threshold
#'   (0.235).
#'
#' @return The input `feature_df` with two added columns:
#'   `predicted_diabetes_prob` (numeric, probability in `[0, 1]` of the
#'   reported-diabetes positive class) and `predicted_diabetes_status`
#'   (`"Reported diabetes"` or `"No reported diabetes (incl. prediabetes)"`,
#'   positive when probability is greater than or equal to `positive_threshold`,
#'   negative otherwise).
#'
#' @export
#'
#' @examples
#' example_df <- read.csv(
#'   system.file("extdata", "example_input.csv",
#'               package = "diabRiskPrediction", mustWork = TRUE),
#'   stringsAsFactors = FALSE
#' )
#' predict_diabetes(example_df)
predict_diabetes <- function(model = NULL, feature_df = NULL,
                             positive_threshold = load_threshold()) {
  # Allow predict_diabetes(feature_df) to use the bundled model.
  if (is.null(feature_df)) {
    feature_df <- model
    model <- NULL
  }

  # --- Input validation -----------------------------------------------------
  if (!is.data.frame(feature_df)) {
    stop("`feature_df` must be a data frame of BRFSS health indicators.")
  }
  if (nrow(feature_df) == 0) {
    stop("`feature_df` contains no records.")
  }
  if (!is.numeric(positive_threshold) ||
      length(positive_threshold) != 1 ||
      is.na(positive_threshold) ||
      positive_threshold < 0 || positive_threshold > 1) {
    stop("`positive_threshold` must be a single numeric value in [0, 1].")
  }

  if (anyDuplicated(names(feature_df))) {
    stop("Input contains duplicate column names.")
  }
  if (any(c("predicted_diabetes_prob", "predicted_diabetes_status") %in% names(feature_df))) {
    stop("Input contains reserved prediction output columns.")
  }
  required <- diabetes_features()
  missing <- setdiff(required, colnames(feature_df))
  if (length(missing) > 0) {
    stop("Missing required feature columns: ",
         paste(missing, collapse = ", "))
  }

  non_numeric <- required[!vapply(feature_df[required], is.numeric, logical(1))]
  if (length(non_numeric) > 0) {
    stop("The following required columns must be numeric: ",
         paste(non_numeric, collapse = ", "))
  }
  has_na <- required[vapply(feature_df[required],
                            function(x) any(is.na(x)), logical(1))]
  if (length(has_na) > 0) {
    stop("Missing values are not allowed in the required predictors: ",
         paste(has_na, collapse = ", "))
  }

  non_finite <- required[vapply(feature_df[required],
                                function(x) any(!is.finite(x)), logical(1))]
  if (length(non_finite)) {
    stop("Non-finite values are not allowed: ", paste(non_finite, collapse = ", "))
  }
  ranges <- list(Age = 1:13, Education = 1:6, Income = 1:8,
                 GenHlth = 1:5, MentHlth = 0:30, PhysHlth = 0:30)
  binary <- setdiff(required, c(names(ranges), "BMI"))
  for (col in binary) ranges[[col]] <- 0:1
  for (col in names(ranges)) {
    if (any(!feature_df[[col]] %in% ranges[[col]])) {
      stop("Invalid survey code in ", col, ".")
    }
  }
  if (any(feature_df$BMI <= 0)) stop("BMI must be positive.")

  newdata <- as.data.frame(feature_df, stringsAsFactors = FALSE)
  for (col in placeholder_columns()) {
    if (!col %in% colnames(newdata)) newdata[[col]] <- 0
  }

  if (is.null(model)) model <- load_diabetes_model()

  # --- Probability extraction ------------------------------------------------
  prob_tbl <- predict(model, new_data = newdata, type = "prob")
  prob_col <- grep("^\\.pred_1$", colnames(prob_tbl), value = TRUE)
  if (length(prob_col) != 1) {
    stop("Expected positive-class probability column '.pred_1' was not found ",
         "in the model prediction output.")
  }
  prob_positive <- as.numeric(prob_tbl[[prob_col]])
  if (length(prob_positive) != nrow(feature_df) ||
      any(!is.finite(prob_positive)) ||
      any(prob_positive < 0 | prob_positive > 1)) {
    stop("Model returned probabilities outside [0, 1].")
  }

  labels <- class_labels()
  feature_df$predicted_diabetes_prob <- prob_positive
  feature_df$predicted_diabetes_status <- ifelse(
    prob_positive >= positive_threshold,
    labels[["positive"]],
    labels[["negative"]]
  )
  return(feature_df)
}
