asset <- function(...) system.file(..., package = "boulinguaR", mustWork = TRUE)

hashes <- function() {
  lines <- readLines(asset("extdata", "SHA256SUMS"))
  stats::setNames(substr(lines, 1, 64), sub("\\.sqlite$", "", substring(lines, 67)))
}

unpack_course <- function(id, destination) {
  stopifnot(length(id) == 1L, id %in% names(hashes()))
  input <- xzfile(asset("extdata", paste0(id, ".xz")), "rb")
  on.exit(close(input))
  data <- readBin(input, "raw", 32L * 1024L^2)
  if (digest::digest(data, "sha256", serialize = FALSE) != hashes()[[id]]) {
    stop("Kursdaten besch\u00e4digt.")
  }
  writeBin(data, destination)
  invisible(destination)
}

#' Save a standalone SQLite course or the entire catalogue
#'
#' @param file A new destination file. Existing files are never replaced.
#' @param course Course identifier from [courses()] or "boulingua" for all courses.
#' @return Path to the written database, invisibly.
#' @examples
#' path <- tempfile(fileext = ".sqlite")
#' export_course(path, "daf-a1")
#' courses(path)
#' unlink(path)
#' @export
export_course <- function(file, course = "boulingua") {
  if (file.exists(file)) stop("Zieldatei existiert bereits.")
  unpack_course(course, file)
}

catalog_path <- function(db = NULL) {
  if (is.null(db)) {
    db <- file.path(tempdir(), paste0("boulingua-", hashes()[[1]], ".sqlite"))
    if (!file.exists(db)) unpack_course("boulingua", db)
  }
  if (!file.exists(db) || !digest::digest(file = db, algo = "sha256") %in% hashes()) {
    stop("Bitte eine unver\u00e4nderte Kursdatenbank dieser Paketversion verwenden.")
  }
  db
}

read_catalog <- function(db = NULL) {
  con <- DBI::dbConnect(RSQLite::SQLite(), catalog_path(db), flags = RSQLite::SQLITE_RO)
  on.exit(DBI::dbDisconnect(con))
  list(courses = DBI::dbGetQuery(con, "SELECT * FROM courses ORDER BY course"),
       units = DBI::dbGetQuery(con, "SELECT * FROM units ORDER BY course,number"),
       steps = DBI::dbGetQuery(con, "SELECT * FROM steps ORDER BY unit,position"),
       fields = DBI::dbGetQuery(con, "SELECT * FROM fields ORDER BY unit,phase,position"))
}

#' Inspect lessons and digital worksheet fields
#'
#' @param db Optional path to an unmodified course database for this version.
#' @param course Course identifier.
#' @param number Unit number, from 1 to 12.
#' @return A course data frame or a list of unit metadata, steps and form fields.
#' @examples
#' head(courses())
#' lesson("daf-a1", 1)$steps$phase
#' @export
courses <- function(db = NULL) read_catalog(db)$courses

#' @rdname courses
#' @export
lesson <- function(course, number, db = NULL) {
  catalog <- read_catalog(db)
  info <- catalog$units
  stopifnot(length(course) == 1L, length(number) == 1L)
  selected <- which(info$course == course & info$number == number)
  if (length(selected) != 1L) stop("Unbekannte Einheit.")
  pick_lesson(catalog, info$unit[selected])
}

pick_lesson <- function(catalog, unit) {
  list(info = catalog$units[catalog$units$unit == unit, , drop = FALSE],
       steps = catalog$steps[catalog$steps$unit == unit, , drop = FALSE],
       fields = catalog$fields[catalog$fields$unit == unit, , drop = FALSE])
}
