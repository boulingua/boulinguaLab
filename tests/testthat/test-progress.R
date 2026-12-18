test_that("a course can be completed, reopened and reviewed independently", {
  p <- tempfile()
  d <- read_catalog()
  con <- open_record(p)
  initial <- plan_rows(d, history_rows(con, d), "daf-a1")
  expect_equal(initial$number, 1:12)
  fields <- d$fields
  core <- fields[fields$unit %in% initial$unit & fields$phase %in% c("practise", "apply"), ]
  core$answer <- paste("Test", seq_len(nrow(core)))
  core$spoken <- core$phase == "apply"
  save_drafts(con, core)
  expect_equal(nrow(history_rows(con, d)), 0)
  expect_false(any(plan_rows(d, history_rows(con, d), "daf-a1")$completed))
  submit(con, core, 100)
  attempt(con, core$field[1], "revised", FALSE, "Selbst", 30)
  bookmark(con, core$unit[1], core$phase[1])
  DBI::dbDisconnect(con)
  con <- open_record(p)
  expect_equal(fetch_drafts(con, core)$answer, core$answer)
  expect_equal(DBI::dbGetQuery(con, "SELECT unit FROM bookmark")$unit, core$unit[1])
  DBI::dbDisconnect(con)
  history <- practice_history(p)
  expect_equal(sum(history$spoken), 12)
  day <- as.Date(history$stamp[1])
  plan <- study_plan("daf-a1", p, today = day + 1)
  expect_equal(sum(plan$completed), 12)
  expect_identical(plan$unit[1], core$unit[1])
  expect_identical(plan$phase[1], core$phase[1])
  expect_equal(plan$priority[1], 1)
  expect_true(all(plan$priority[-1] == 4))
  expect_false(any(study_plan("daf-a2", p)$completed))
  unlink(p)
})

test_that("word tests require complete entries and distinguish accents", {
  con <- open_record(":memory:")
  f <- lesson("daf-a1", 1)$fields
  f <- f[f$kind == "recall", ]
  f$answer <- ""
  f$spoken <- FALSE
  expect_error(submit(con, f))
  f$answer[1] <- "hallo"
  expect_error(submit(con, f))
  f$answer <- f$expected
  f$answer[1] <- " HALLO "
  f$answer[5] <- "Tschuss"
  submit(con, f)
  expect_equal(DBI::dbGetQuery(con, "SELECT score FROM attempts ORDER BY id")$score,
               c(100, 100, 100, 100, 0, 100))
  DBI::dbDisconnect(con)
})

test_that("an existing unrelated database remains intact", {
  p <- tempfile()
  con <- DBI::dbConnect(RSQLite::SQLite(), p)
  DBI::dbExecute(con, "CREATE TABLE unrelated(a INTEGER)")
  DBI::dbDisconnect(con)
  expect_error(open_record(p))
  unlink(p)
})

test_that("a different database with a drafts table stays unchanged", {
  p <- tempfile()
  con <- DBI::dbConnect(RSQLite::SQLite(), p)
  DBI::dbExecute(con, "CREATE TABLE drafts(note TEXT)")
  DBI::dbDisconnect(con)
  before <- digest::digest(file = p)
  expect_error(open_record(p), "progress file")
  expect_identical(digest::digest(file = p), before)
  unlink(p)
})
