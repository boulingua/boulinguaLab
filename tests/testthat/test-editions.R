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

test_that("only adapted lessons show the localized sources and review notice", {
  data <- lesson("daf-a1", 1)
  plan <- data.frame(unit = data$info$unit, done = 0, total = 1, completed = FALSE)
  markup <- function(lang, ui) as.character(unit_view(data, "activate",
    data.frame(), data.frame(), plan, lang, FALSE, FALSE, ui))
  for (language in interfaces) {
    ui <- messages(language)
    text <- markup("es", ui)
    expect_match(text, ui$practiceNote, fixed = TRUE)
    expect_match(text, "DaF")
    expect_match(text, "EFL")
    expect_match(text, "FLE")
    expect_match(text, "CTTIR")
    expect_match(text, "KISSKI")
    expect_false(grepl("KISSKI", markup(language, ui), fixed = TRUE))
  }
})

test_that("optional editions and single courses use distinct positions", {
  two <- data.frame(repo = c("ele", "ele"), course = c("ele-a1", "ele-a2"))
  other <- data.frame(repo = c("ils", "ils"), course = c("ils-a1", "ils-a2"))
  slots <- c(bookmark_slot(two), bookmark_slot(other),
             bookmark_slot(two[1L, ]), bookmark_slot(two[2L, ]),
             bookmark_slot(rbind(two, other)))
  expect_identical(anyDuplicated(slots), 0L)
  expect_identical(bookmark_slot(two), bookmark_slot(two[2:1, ]))
})
