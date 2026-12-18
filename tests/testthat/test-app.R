test_that("a local session saves edits before navigating and rejects stale events", {
  d <- read_catalog()
  path <- tempfile()
  first <- pick_lesson(d, d$units$unit[1])
  id <- first$fields$field[first$fields$phase == "activate"]
  input1 <- list(action = "phase", value = "practise", version = 1L, rating = "",
                 answers = stats::setNames(list("Hallo"), id), spoken = list())
  shiny::testServer(app_server(d, path), {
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
