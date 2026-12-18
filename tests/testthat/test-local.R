test_that("inference requires adequate memory and explicit GPU selection", {
  hw <- list(cores = 2L, ram = 3, gpu = 15)
  expect_identical(fit(hw, 3, TRUE), "")
  hw$ram <- 8
  expect_identical(fit(hw, 3), "CPU")
  expect_identical(fit(hw, 6), "")
  expect_identical(fit(hw, 6, TRUE), "GPU")
  hw$gpu <- 1
  expect_identical(fit(hw, 6, TRUE), "")
  hw$cores <- 10
  hw$ram <- 24
  expect_identical(fit(hw, 9.1), "CPU")
  expect_error(install_model("example:cloud"))
  expect_error(review_answer("task", "  ", "de"))
  expect_false(speech_ready(hw, ""))
})

test_that("an invalid port cannot select a remote server", {
  old <- Sys.getenv("BOULINGUA_OLLAMA_PORT", unset = NA)
  on.exit(if (is.na(old)) Sys.unsetenv("BOULINGUA_OLLAMA_PORT") else
            Sys.setenv(BOULINGUA_OLLAMA_PORT = old))
  Sys.setenv(BOULINGUA_OLLAMA_PORT = "11434@example.com")
  expect_error(endpoint())
  Sys.setenv(BOULINGUA_OLLAMA_PORT = "1234")
  expect_equal(endpoint(), "http://127.0.0.1:1234")
})

test_that("invalid, partial and out-of-range model replies do not get a score", {
  r <- list(done = TRUE, response = '{"correction":"a","feedback":"b","next_step":"c","score":75}')
  expect_equal(check_output(r)$score, 75)
  r$done_reason <- "length"
  expect_error(check_output(r))
  r$done_reason <- "stop"
  r$response <- sub("75", "105", r$response)
  expect_error(check_output(r))
  r$response <- '{"score":99}'
  expect_error(check_output(r))
  r$response <- "bad output"
  expect_error(check_output(r))
})
