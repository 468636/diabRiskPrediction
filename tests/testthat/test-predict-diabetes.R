example_df <- read.csv(
  system.file("extdata", "example_input.csv", package = "diabRiskPrediction"),
  stringsAsFactors = FALSE
)
expected <- read.csv(
  system.file("extdata", "expected_predictions.csv", package = "diabRiskPrediction"),
  stringsAsFactors = FALSE
)

test_that("prediction with bundled model returns probabilities in [0, 1]", {
  res <- predict_diabetes(example_df)
  expect_true(all(res$predicted_diabetes_prob >= 0))
  expect_true(all(res$predicted_diabetes_prob <= 1))
})

test_that("prediction matches reference probabilities", {
  res <- predict_diabetes(example_df)
  expect_equal(res$predicted_diabetes_prob, expected$.pred_1, tolerance = 1e-6)
})

test_that("explicit model argument still works (backward compatible)", {
  model <- load_diabetes_model()
  res <- predict_diabetes(model, example_df)
  expect_equal(res$predicted_diabetes_prob, expected$.pred_1, tolerance = 1e-6)
})

test_that("status labels use the confirmed class definition", {
  res <- predict_diabetes(example_df)
  expect_true(all(res$predicted_diabetes_status %in%
    c("Reported diabetes", "No reported diabetes (incl. prediabetes)")))
  # First record: 0.4645 >= 0.235 -> positive; the rest are negative.
  expect_equal(res$predicted_diabetes_status[1], "Reported diabetes")
  expect_equal(unique(res$predicted_diabetes_status[-1]),
               "No reported diabetes (incl. prediabetes)")
})

test_that("missing required column raises an error", {
  bad <- example_df[, setdiff(colnames(example_df), "BMI")]
  expect_error(predict_diabetes(bad), "Missing required feature columns")
})

test_that("non-numeric required column raises an error", {
  bad <- example_df
  bad$Age <- as.character(bad$Age)
  expect_error(predict_diabetes(bad), "must be numeric")
})

test_that("NA in a required predictor raises an error", {
  bad <- example_df
  bad$BMI[1] <- NA
  expect_error(predict_diabetes(bad), "Missing values are not allowed")
})

test_that("threshold outside [0, 1] raises an error", {
  expect_error(predict_diabetes(example_df, positive_threshold = 1.5),
               "positive_threshold.*\\[0, 1\\]")
  expect_error(predict_diabetes(example_df, positive_threshold = -0.1),
               "positive_threshold.*\\[0, 1\\]")
})

test_that("custom threshold changes the class assignment", {
  low <- predict_diabetes(example_df, positive_threshold = 0.05)
  high <- predict_diabetes(example_df, positive_threshold = 0.50)
  expect_equal(sum(low$predicted_diabetes_status == "Reported diabetes"), 3L)
  expect_equal(sum(high$predicted_diabetes_status == "Reported diabetes"), 0L)
  expect_equal(low$predicted_diabetes_prob, high$predicted_diabetes_prob)
})

test_that("invalid survey codes and non-finite values are rejected", {
  for (col in c("Age", "Education", "Income", "GenHlth", "MentHlth", "PhysHlth", "HighBP")) {
    bad <- example_df
    bad[[col]][1] <- 99
    expect_error(predict_diabetes(bad), "Invalid survey code")
  }
  bad <- example_df
  bad$Age[1] <- 2.5
  expect_error(predict_diabetes(bad), "Invalid survey code")
  bad <- example_df
  bad$BMI[1] <- -1
  expect_error(predict_diabetes(bad), "BMI must be positive")
  for (value in c(Inf, -Inf)) {
    bad$BMI[1] <- value
    expect_error(predict_diabetes(bad), "Non-finite")
  }
})

test_that("placeholder columns are optional and named input works", {
  input <- example_df[, diabRiskPrediction:::diabetes_features(), drop = FALSE]
  res <- predict_diabetes(feature_df = input)
  expect_equal(res$predicted_diabetes_prob, expected$.pred_1, tolerance = 1e-6)
  expect_identical(res$predicted_diabetes_status, expected$predicted_diabetes_status)
  expect_identical(res[names(input)], input)
})

test_that("invalid input shape and thresholds are rejected", {
  expect_error(predict_diabetes(list()), "data frame")
  expect_error(predict_diabetes(example_df[0, ]), "no records")
  for (threshold in list(NA_real_, Inf, c(0.2, 0.3), numeric(), "0.2")) {
    expect_error(predict_diabetes(example_df, positive_threshold = threshold), "positive_threshold")
  }
  bad <- example_df
  names(bad)[2] <- names(bad)[1]
  expect_error(predict_diabetes(bad), "duplicate")
  bad <- example_df
  bad$predicted_diabetes_prob <- 0
  expect_error(predict_diabetes(bad), "reserved")
})

test_that("reference labels and inclusive threshold rule agree", {
  model <- load_diabetes_model()
  res <- predict_diabetes(model, example_df)
  expect_identical(res$predicted_diabetes_status, expected$predicted_diabetes_status)
  at_cutoff <- predict_diabetes(model, example_df, positive_threshold = res$predicted_diabetes_prob[1])
  expect_identical(at_cutoff$predicted_diabetes_status[1], "Reported diabetes")
})
