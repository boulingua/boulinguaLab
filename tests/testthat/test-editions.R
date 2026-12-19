test_that("optional editions have pinned immutable sources", {
  e <- practice_editions()
  expect_equal(nrow(e), 15L)
  expect_equal(anyDuplicated(e$language), 0L)
  expect_false(any(e$language %in% interfaces))
  expect_true(all(endsWith(e$url, paste0("/", e$code, ".sqlite"))))
  expect_true(all(startsWith(e$url, paste0("https://raw.githubusercontent.com/boulingua/",
     e$code, "/", e$revision, "/static/lab/"))))
  dest <- tempfile()
  on.exit(unlink(dest))
  expect_error(download_practice("unknown", dest))
  writeLines("keep", dest)
  expect_error(download_practice("ele", dest), "already exists")
  expect_equal(readLines(dest), "keep")
  expect_error(catalog_path(dest), "unmodified")
})

test_that("the sidebar distinguishes installed courses from language editions", {
  d <- read_catalog()
  c <- d$courses[1, ]
  c$lang <- "es"
  c$language <- "Spanish"
  d$courses <- c
  p <- data.frame(number = 1L, completed = FALSE, title = "Unit", unit = "u")
  html <- as.character(side_view(d, c$course, "u", p, messages("en")))
  expect_match(html, "Spanish")
  expect_match(html, "20 courses")
  expect_false(grepl('id="pack"', html, fixed = TRUE))
})

test_that("a local reader can target only the marked passage", {
  body <- paste(c("One.", "Aufgabe", "**Aus dem Text**", "Word", "### Sprachhilfe",
                  "Help", "Hinweis"), collapse = "\n\n")
  html <- as.character(practice_text(body, "fa", ui = messages("de")))
  expect_match(html, 'lang="fa" dir="rtl"')
  expect_match(html, 'lang="de"')
  expect_length(gregexpr("read-passage", html, fixed = TRUE)[[1]], 1L)
  expect_match(html, 'id="read-passage" hidden')
  expect_false(grepl("read-passage", as.character(practice_text(body, "el"))))
  exam <- "Info\n\n## Lesetext\n\nExample\n\nAufgabe"
  html <- as.character(practice_text(exam, "es", TRUE, messages("fr")))
  expect_match(html, 'lang="es" dir="ltr"')
  expect_false(grepl("read-passage", html))
  expect_error(practice_text("Unknown format", "es"))
})
