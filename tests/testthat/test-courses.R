test_that("all source units have the learner sequence, practice and materials", {
  d <- read_catalog()
  expect_equal(nrow(d$courses), 60)
  expect_true(all(table(d$courses$lang) == 20))
  expect_true(all(table(d$courses$label) == 3))
  expect_equal(nrow(d$units), 720)
  expect_equal(length(unique(d$steps$body[d$steps$phase == "exam"])), 720)
  expect_true(all(table(d$units$course) == 12))
  expect_equal(sum(d$fields$kind == "word"), 4190)
  expect_true(all(nzchar(d$units$solutions)))
  expect_true(all(grepl("^https://boulingua.github.io/.+/materials/worksheets/.*[.]pdf$", d$units$worksheet)))
  expect_false(any(grepl("-teacher[.]pdf|teacher-notes|role=.key|[{][{]<", c(d$units$worksheet, d$units$slides,
                                                       d$units$exam_pdf, d$steps$body))))
  expect_false(any(grepl("Answer key|Expected-answer|Listening script . teacher|Corrig. et guide", d$steps$body)))
  expect_equal(nrow(d$fields), 17985)
  expect_equal(anyDuplicated(d$fields$field), 0L)
  tasks <- subset(d$fields, d$fields$phase == "practise")
  sets <- vapply(split(tasks$prompt, tasks$unit), paste, collapse = "\n", FUN.VALUE = character(1))
  expect_equal(length(unique(sets)), 720)
  steps <- split(d$steps$phase, d$steps$unit)
  required <- c("activate", "input", "practise", "apply", "reflect", "exam")
  expect_true(all(vapply(steps, function(x) identical(intersect(x, required), required), logical(1))))
  f <- d$fields
  expect_true(all(table(f$unit[f$phase == "practise"]) >= 2))
  expect_true(all(nzchar(f$prompt)))
  expect_true(all(nzchar(f$expected[f$kind == "recall"])))
  expect_error(lesson("missing", 1))
})

test_that("every downloadable database works in isolation and has no learner tables", {
  for (course in names(hashes())) {
    dest <- tempfile(fileext = ".sqlite")
    export_course(dest, course)
    expect_error(export_course(dest, course))
    actual <- courses(dest)$course
    if (course != "boulingua") expect_identical(actual, course)
    con <- DBI::dbConnect(RSQLite::SQLite(), dest, flags = RSQLite::SQLITE_RO)
    expect_setequal(DBI::dbListTables(con), c("sources", "courses", "units", "steps", "fields", "illustrations"))
    imgs <- DBI::dbGetQuery(con, "SELECT id, svg, sha256 FROM illustrations")
    ids <- DBI::dbGetQuery(con, "SELECT DISTINCT cartoon FROM units")$cartoon
    expect_setequal(imgs$id, ids)
    expect_true(all(vapply(seq_len(nrow(imgs)), function(j) {
      digest::digest(charToRaw(enc2utf8(imgs$svg[j])), algo = "sha256", serialize = FALSE) == imgs$sha256[j]
    }, logical(1))))
    expect_equal(nrow(DBI::dbGetQuery(con, "PRAGMA foreign_key_check")), 0L)
    expect_identical(DBI::dbGetQuery(con, "PRAGMA integrity_check")[[1]], "ok")
    DBI::dbDisconnect(con)
    unlink(dest)
  }
  writeLines("not a course", dest)
  expect_error(courses(dest))
  unlink(dest)
})

test_that("field sets from earlier units cannot overwrite current work", {
  f <- lesson("daf-a1", 1)$fields[1, ]
  expect_error(parse_fields(f, list(old = "answer"), list()))
  id <- f$field
  parsed <- parse_fields(f, stats::setNames(list("<script>"), id), list())
  expect_match(as.character(field_view(parsed, data.frame(), FALSE, FALSE)), "&lt;script&gt;")
})
