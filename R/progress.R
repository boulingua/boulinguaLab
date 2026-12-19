#' Location of the private progress database
#' @return A file name in the current user's data directory.
#' @export
progress_path <- function() {
  path <- file.path(tools::R_user_dir("boulinguaLab", "data"), "learning.sqlite")
  legacy <- file.path(tools::R_user_dir("boulinguaR", "data"), "learning.sqlite")
  if (!file.exists(path) && file.exists(legacy)) legacy else path
}

open_record <- function(path) {
  if (!dir.exists(dirname(path))) dir.create(dirname(path), recursive = TRUE, mode = "0700")
  new <- !file.exists(path)
  con <- DBI::dbConnect(RSQLite::SQLite(), path)
  if (new && file.exists(path)) Sys.chmod(path, "0600")
  tryCatch({
    DBI::dbExecute(con, "PRAGMA busy_timeout=5000")
    tables <- DBI::dbListTables(con)
    schema <- list(drafts = c("field", "answer", "spoken"),
                   attempts = c("id", "field", "answer", "spoken", "source", "score", "feedback", "stamp"),
                   advice = c("course", "latest", "day", "model", "plan"),
                   bookmark = c("slot", "unit", "phase"))
    if (length(tables) && (!setequal(tables, names(schema)) ||
        !all(vapply(tables, function(t) identical(DBI::dbListFields(con, t), schema[[t]]), logical(1))))) {
      stop("Choose a separate progress file.")
    }
    DBI::dbExecute(con, "CREATE TABLE IF NOT EXISTS drafts(
      field TEXT PRIMARY KEY, answer TEXT NOT NULL, spoken INTEGER NOT NULL)")
    DBI::dbExecute(con, "CREATE TABLE IF NOT EXISTS attempts(
      id INTEGER PRIMARY KEY, field TEXT NOT NULL, answer TEXT NOT NULL, spoken INTEGER NOT NULL,
      source TEXT NOT NULL, score REAL, feedback TEXT, stamp TEXT NOT NULL)")
    DBI::dbExecute(con, "CREATE INDEX IF NOT EXISTS by_field ON attempts(field,id)")
    DBI::dbExecute(con, "CREATE TABLE IF NOT EXISTS advice(
      course TEXT PRIMARY KEY, latest INTEGER, day TEXT, model TEXT, plan TEXT)")
    DBI::dbExecute(con, "CREATE TABLE IF NOT EXISTS bookmark(
      slot TEXT PRIMARY KEY, unit TEXT, phase TEXT)")
    con
  }, error = function(e) {
    DBI::dbDisconnect(con)
    stop(e)
  })
}

# Keep each catalogue's reading position in the existing bookmark table.
# Older versions saved a single position in the "last" slot.
bookmark_slot <- function(courses) {
  if (nrow(courses) == 1L) return(paste0("course:", courses$course))
  repos <- unique(courses$repo)
  if (length(repos) == 1L) return(paste0("edition:", repos))
  "library"
}

bookmark <- function(con, unit, phase, slot = "last") {
  DBI::dbExecute(con, "INSERT OR REPLACE INTO bookmark VALUES (?,?,?)",
                 params = list(slot, unit, phase))
}

fetch_drafts <- function(con, fields) {
  if (!nrow(fields)) {
    fields$answer <- character()
    fields$spoken <- logical()
    return(fields)
  }
  slots <- paste(rep("?", nrow(fields)), collapse = ",")
  saved <- DBI::dbGetQuery(con, paste0("SELECT * FROM drafts WHERE field IN (", slots, ")"),
                           params = as.list(fields$field))
  i <- match(fields$field, saved$field)
  fields$answer <- ifelse(is.na(i), "", saved$answer[i])
  fields$spoken <- !is.na(i) & saved$spoken[i] == 1
  fields
}

save_drafts <- function(con, fields) {
  if (!nrow(fields)) return(invisible(NULL))
  DBI::dbWithTransaction(con, {
    DBI::dbExecute(con, "INSERT OR REPLACE INTO drafts VALUES (?,?,?)",
                   params = list(fields$field, fields$answer, as.integer(fields$spoken)))
  })
}

attempt <- function(con, field, answer, spoken, source, score = NA_real_, feedback = "") {
  DBI::dbExecute(con, "INSERT INTO attempts(field,answer,spoken,source,score,feedback,stamp)
                         VALUES (?,?,?,?,?,?,?)",
                 params = list(field, answer, as.integer(spoken), source, score, feedback,
                               format(Sys.time(), "%Y-%m-%d %H:%M:%S", tz = "UTC")))
}

normalise <- function(x) {
  stringi::stri_trans_nfc(stringi::stri_trans_tolower(trimws(chartr("\u2019", "'", x)), locale = "de"))
}

submit <- function(con, fields, rating = NA_real_) {
  entries <- fields[nzchar(trimws(fields$answer)), , drop = FALSE]
  if (!nrow(entries)) stop("Bitte zuerst eine Antwort eingeben.")
  if (all(fields$kind == "recall") && nrow(entries) != nrow(fields)) {
    stop("F\u00fclle f\u00fcr den Worttest alle Felder aus.")
  }
  DBI::dbWithTransaction(con, {
    for (i in seq_len(nrow(entries))) {
      f <- entries[i, ]
      if (f$kind == "recall") {
        match <- normalise(f$answer) == normalise(f$expected)
        attempt(con, f$field, f$answer, FALSE, "Worttest", 100 * match,
                if (match) "Richtig" else paste("Gesucht war", f$expected))
      } else {
        attempt(con, f$field, f$answer, f$spoken, if (is.na(rating)) "Abgabe" else "Selbst",
                if (f$kind == "check") NA_real_ else rating)
      }
    }
  })
}

history_rows <- function(con, catalog) {
  a <- DBI::dbGetQuery(con, "SELECT * FROM attempts ORDER BY id DESC")
  f <- catalog$fields
  i <- match(a$field, f$field)
  a$unit <- f$unit[i]
  a$phase <- f$phase[i]
  a[!is.na(i), , drop = FALSE]
}

#' Study history and practice priorities
#'
#' @param progress Path of the learner's private database.
#' @param db Optional unmodified course export (0.1.0 through 0.3.0) or a file listed by [practice_editions()].
#' @param course Course identifier.
#' @param interface Language of built-in action labels and feedback in the
#'   returned data. Stored answers and model suggestions keep their language.
#' @param today Date used to determine review priorities.
#' @return A data frame of attempts, newest first, or one row per unit in the
#'   selected course ordered by review priority. Scores are practice indicators.
#' @examples
#' p <- tempfile()
#' head(study_plan("daf-a1", p))
#' unlink(p)
#' @export
practice_history <- function(progress = progress_path(), db = NULL, interface = "en") {
  ui <- messages(interface)
  catalog <- read_catalog(db)
  con <- open_record(progress)
  on.exit(DBI::dbDisconnect(con))
  h <- history_rows(con, catalog)
  quiz <- which(h$source == "Worttest")
  for (i in quiz) h$feedback[i] <- feedback_text(h[i, ], ui)
  h$source <- built_in(h$source, ui)
  h
}

#' @rdname practice_history
#' @export
study_plan <- function(course, progress = progress_path(), db = NULL, today = Sys.Date(),
                       interface = "en") {
  ui <- messages(interface)
  catalog <- read_catalog(db)
  con <- open_record(progress)
  on.exit(DBI::dbDisconnect(con))
  p <- plan_rows(catalog, history_rows(con, catalog), course, today)
  p$action <- built_in(p$action, ui)
  p
}

plan_rows <- function(catalog, history, course, today = Sys.Date()) {
  u <- catalog$units
  u <- u[u$course == course, c("unit", "number", "title", "skills")]
  if (!nrow(u)) stop("Unknown course.")
  u$completed <- FALSE
  u$done <- u$total <- 0L
  u$score <- NA_real_
  u$due <- as.Date(NA)
  u$priority <- 3L
  u$phase <- "activate"
  u$action <- "Mit dem Einstieg beginnen"
  for (i in seq_len(nrow(u))) {
    id <- u$unit[i]
    f <- catalog$fields
    required <- f[f$unit == id & f$phase %in% c("practise", "apply"), ]
    h <- history[history$unit == id, ]
    checked <- required$field %in% h$field
    u$done[i] <- sum(checked)
    u$total[i] <- nrow(required)
    u$completed[i] <- all(checked)
    scores <- h[!is.na(h$score), ]
    scores <- scores[!duplicated(scores$field), ]
    if (nrow(scores)) {
      # Equal weight per activity, independent of worksheet length.
      by_phase <- tapply(scores$score, scores$phase, mean)
      u$score[i] <- round(mean(by_phase))
      weak <- names(which.min(by_phase))
      last <- max(as.Date(scores$stamp[scores$phase == weak]))
      gap <- if (min(by_phase) < 60) 1 else if (min(by_phase) < 85) 3 else 7
      u$due[i] <- last + gap
    }
    if (all(checked)) {
      u$priority[i] <- 4L
      u$phase[i] <- if (nrow(scores)) weak else "reflect"
      u$action[i] <- if (nrow(scores)) "Wiederholung einplanen" else "Lernziele einsch\u00e4tzen"
    } else if (nrow(h)) {
      u$priority[i] <- 2L
      u$phase[i] <- required$phase[which(!checked)[1]]
      u$action[i] <- "Offene Aufgaben bearbeiten"
    }
    if (nrow(scores) && u$due[i] <= today) {
      u$priority[i] <- 1L
      u$phase[i] <- weak
      u$action[i] <- "Heute wiederholen"
    }
  }
  u[order(u$priority, u$due, u$number, na.last = TRUE), ]
}
