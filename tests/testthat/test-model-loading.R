test_that("bundled model loads as a fitted workflow", {
  model <- load_diabetes_model()
  expect_s3_class(model, "workflow")
})

test_that("bundled threshold is a single value in [0, 1]", {
  thr <- diabRiskPrediction:::load_threshold()
  expect_length(thr, 1)
  expect_type(thr, "double")
  expect_equal(thr, 0.235)
  expect_true(thr >= 0 && thr <= 1)
})
