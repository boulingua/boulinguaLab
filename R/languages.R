# Interface strings are independent of course content and stored answers.
interfaces <- c("de", "fr", "en")
language_data <- local({
  out <- NULL
  function() {
    if (is.null(out)) {
      rows <- utils::read.delim(asset("app", "languages.txt"), sep = "|", quote = "",
                                fileEncoding = "UTF-8", colClasses = "character",
                                row.names = 1, check.names = FALSE)
      stopifnot(setequal(names(rows), interfaces), !anyNA(rows), all(nzchar(as.matrix(rows))))
      out <<- rows
    }
    out
  }
})

messages <- function(language) {
  stopifnot(is.character(language), length(language) == 1L, language %in% interfaces)
  data <- language_data()
  stats::setNames(as.list(data[[language]]), rownames(data))
}

# Translate only built-in prompts, status labels and errors. Never substitute
# inside free text, original exercise prompts, or a learner's answers.
built_in <- function(x, ui) {
  table <- language_data()
  i <- match(x, table$de)
  if (any(!is.na(i))) x[!is.na(i)] <- unlist(ui[rownames(table)[i[!is.na(i)]]], use.names = FALSE)
  x
}

activity_names <- function(ui) {
  unlist(ui[c("activate", "input", "words", "practise", "apply", "reflect", "exam", "recall")])
}

feedback_text <- function(row, ui) {
  if (row$source != "Worttest") return(row$feedback)
  if (row$score == 100) return(ui$right)
  sub("^Gesucht war ", paste0(ui$expected, " "), row$feedback)
}

interface_control <- function(language, ui) {
  current <- match(language, interfaces)
  native <- c("Deutsch", "Fran\u00e7ais", "English")
  tags$div(class = "language-picker",
    tags$label('for' = "interface", ui$interface),
    tags$div(class = "language-rail",
      tags$input(id = "interface", type = "range", min = 1, max = 3, step = 1,
                 value = current, 'aria-valuetext' = native[current]),
      tags$div(class = "language-names",
        lapply(seq_along(interfaces), function(i) {
          tags$button(type = "button", 'data-locale' = interfaces[i],
                      'aria-pressed' = if (current == i) "true" else "false",
                      lang = interfaces[i], 'aria-label' = native[i], title = native[i],
                      toupper(interfaces[i]))
        }))))
}

client_messages <- function(ui) {
  keys <- c("cancel", "stopFirst", "confirm", "saving", "saved", "unsupported",
            "speak", "tryAgain", "stop", "mic", "tooLong", "transcript")
  as.character(jsonlite::toJSON(ui[keys], auto_unbox = TRUE))
}

lesson_text <- function(body, phase, ui) {
  if (phase == "words") return(ui$wordHelp)
  if (phase == "recall") return(ui$quizHelp)
  if (phase == "exam") {
    return(gsub(messages("de")$listenHelp, ui$listenHelp, body, fixed = TRUE))
  }
  body
}

# Preferences are kept in a dedicated bookmark slot so earlier program
# versions can still open the same four-table progress database.
saved_interface <- function(con, interface) {
  if (!is.null(interface)) return(match.arg(interface, interfaces))
  row <- DBI::dbGetQuery(con, "SELECT unit FROM bookmark WHERE slot='interface'")
  if (nrow(row) && row$unit %in% interfaces) row$unit else "en"
}
