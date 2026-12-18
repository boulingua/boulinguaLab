test_that("a local session saves edits before navigating and rejects stale events", {
  d <- read_catalog()
  path <- tempfile()
  first <- pick_lesson(d, d$units$unit[1])
  id <- first$fields$field[first$fields$phase == "activate"]
  input1 <- list(action = "phase", value = "practise", version = 1L, rating = "",
                 answers = stats::setNames(list("Hallo"), id), spoken = list())
  shiny::testServer(app_server(d, path, interface = "de"), {
    session$flushReact()
    expect_match(output$page$html, "Begr")
    session$setInputs(event = input1)
    expect_equal(state$phase, "practise")
    input1$answers[[1]] <- "stale"
    input1$action <- "save"
    session$setInputs(event = input1)
    expect_identical(DBI::dbGetQuery(con, "SELECT answer FROM drafts")$answer, "Hallo")
    expect_equal(nrow(history_rows(con, d)), 0)
    f <- fields()
    session$setInputs(event = list(action = "submit", value = "", version = 2L,
      answers = stats::setNames(as.list(rep("Antwort", nrow(f))), f$field), rating = "65",
      spoken = list()))
    expect_equal(nrow(history_rows(con, d)), 5)
    expect_match(output$page$html, "sungshinweise")
  })
  shiny::testServer(app_server(d, path), {
    session$flushReact()
    expect_equal(state$phase, "practise")
    expect_true(all(fields()$answer == "Antwort"))
  })
  unlink(path)
})

test_that("the interface slider keeps course, draft, confidence and bookmark", {
  d <- read_catalog()
  path <- tempfile()
  on.exit(unlink(path))
  expect_error(run_app(interface = "es"))
  expect_identical(names(messages("en")), names(messages("fr")))
  expect_equal(length(unique(rownames(language_data()))), nrow(language_data()))
  shiny::testServer(app_server(d, path), {
    session$flushReact()
    expect_match(output$page$html, 'id="interface"')
    expect_match(output$page$html, 'type="range"')
    expect_equal(state$interface, "en")
    unit <- state$unit
    event <- function(action, value) {
      f <- fields()
      session$setInputs(event = list(action = action, value = value, version = version(),
        answers = stats::setNames(as.list(rep("Hallo", nrow(f))), f$field),
        rating = "65", spoken = list()))
    }
    event("phase", "practise")
    event("interface", "fr")
    expect_match(output$page$html, "Apprendre")
    expect_equal(state$rating, "65")
    expect_true(all(fields()$answer == "Hallo"))
    expect_true(all(vapply(review_jobs(fields(), current(), "Deutsch", "mistral:7b",
                                      FALSE, state$interface),
                           function(job) job$feedback_language == "fr", logical(1))))
    event("interface", "de")
    expect_equal(state$unit, unit)
    expect_equal(state$phase, "practise")
    expect_match(output$page$html, "Lernplan")
    event("interface", "es")
    expect_equal(state$interface, "de")
    expect_equal(nrow(history_rows(con, d)), 0L)
  })
  shiny::testServer(app_server(d, path), {
    session$flushReact()
    expect_equal(state$interface, "de")
    expect_equal(state$phase, "practise")
    expect_true(all(fields()$answer == "Hallo"))
  })
  expect_equal(study_plan("daf-a1", path, interface = "fr")$action[1],
               built_in("Mit dem Einstieg beginnen", messages("fr")))
})
