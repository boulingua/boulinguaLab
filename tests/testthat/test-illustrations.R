test_that("every worksheet carries a local, attributed drawing and matching source", {
  u <- read_catalog()$units
  expect_equal(length(unique(u$cartoon)), 254L)
  expect_equal(length(unique(u$cartoon_sha256)), 254L)
  expect_true(all(nzchar(u$cartoon_alt)))
  expect_true(all(grepl("S. Le Boulanger \u00b7 Boulingua \u00b7 CC BY-SA 4.0", u$cartoon_svg, fixed = TRUE)))
  expect_true(all(grepl("https://creativecommons.org/licenses/by-sa/4.0/", u$cartoon_svg, fixed = TRUE)))
  expect_true(all(endsWith(u$cartoon_source, paste0("/plates/", u$cartoon, ".svg"))))
  expect_false(any(grepl("href=|javascript:|<script|onload=|foreignObject|<image", u$cartoon_svg,
                         ignore.case = TRUE)))
  expect_identical(lesson("daf-a1", 1)$info$cartoon, "001")
  expect_identical(lesson("daf-a1", 2)$info$cartoon, "002")
  expect_identical(lesson("efl-track-e-kl05", 2)$info$cartoon, "002")
})

test_that("the French exam retains its own original visual stimulus", {
  d <- read_catalog()
  s <- d$steps[nzchar(d$steps$stimulus), ]
  expect_equal(nrow(s), 1L)
  expect_equal(s$phase, "exam")
  expect_match(s$unit, "unit08_discussion-sur-stimulus")
  html <- as.character(step_view(s$body, s$stimulus))
  expect_true(any(grepl('class="stimulus"', html, fixed = TRUE)))
  expect_true(startsWith(s$stimulus, "data:image/png;base64,"))
  expect_true(any(grepl(s$stimulus, html, fixed = TRUE)))
  expect_false(any(grepl("stimulus-place.png", html, fixed = TRUE)))
  expect_true(any(grepl("CC BY-SA 4.0", html, fixed = TRUE)))
})

test_that("the app never opens a sidecar belonging to a selected course file", {
  file <- tempfile()
  export_course(file, "daf-a1")
  writeLines("unrelated journal", paste0(file, "-wal"))
  expect_false(identical(catalog_path(file), file))
  expect_identical(courses(file)$course, "daf-a1")
  expect_identical(readLines(paste0(file, "-wal")), "unrelated journal")
  unlink(c(file, paste0(file, "-wal")))
})
