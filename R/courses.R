asset <- function(...) system.file(..., package = "boulinguaLab", mustWork = TRUE)

hashes <- function(manifest = "SHA256SUMS") {
  lines <- readLines(asset("extdata", manifest))
  stats::setNames(substr(lines, 1, 64), sub("\\.sqlite$", "", substring(lines, 67)))
}

# The archive follows manifest order. Read it once per R process.
course_bytes <- local({
  cache <- NULL
  function(id) {
    if (is.null(cache)) {
      sizes <- as.integer(readLines(asset("extdata", "SIZES")))
      stopifnot(length(sizes) == length(hashes()), all(sizes > 0), sum(sizes) < 128 * 1024^2)
      input <- xzfile(asset("extdata", "catalog.xz"), "rb")
      on.exit(close(input))
      data <- lapply(sizes, function(n) readBin(input, "raw", n))
      stopifnot(identical(lengths(data), sizes), !length(readBin(input, "raw", 1)))
      cache <<- stats::setNames(data, names(hashes()))
    }
    cache[[id]]
  }
})

unpack_course <- function(id, destination) {
  stopifnot(length(id) == 1L, id %in% names(hashes()))
  data <- course_bytes(id)
  if (digest::digest(data, "sha256", serialize = FALSE) != hashes()[[id]]) {
    stop("Corrupt course database.")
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
  if (file.exists(file)) stop("Destination already exists.")
  unpack_course(course, file)
}

catalog_path <- function(db = NULL) {
  # Resolve known editions by hash and open a clean snapshot, never adjacent
  # journal files. The 0.1.0 exports have identical tasks and field keys.
  current <- hashes()
  id <- "boulingua"
  if (!is.null(db)) {
    stopifnot(is.character(db), length(db) == 1L, file.exists(db), !dir.exists(db))
    known <- c(current, hashes("SHA256SUMS-0.2.0"), hashes("SHA256SUMS-0.1.0"))
    checksum <- digest::digest(file = db, algo = "sha256")
    if (checksum %in% practice_editions()$sha256) {
      current <- c(current, practice = checksum)
      id <- "practice"
    } else {
      id <- names(known)[match(checksum, known)]
    }
    if (is.na(id)) stop("Select an unmodified course database.")
  }
  path <- file.path(tempdir(), paste0("boulingua-", current[[id]], ".sqlite"))
  if (!file.exists(path)) {
    if (id == "practice") {
      if (!file.copy(db, path, overwrite = FALSE)) stop("Cannot copy course edition.")
    } else unpack_course(id, path)
  }
  if (digest::digest(file = path, algo = "sha256") != current[[id]] ||
      any(file.exists(paste0(path, c("-wal", "-shm", "-journal"))))) {
    stop("Corrupt local course copy.")
  }
  path
}

read_catalog <- function(db = NULL) {
  con <- DBI::dbConnect(RSQLite::SQLite(), catalog_path(db), flags = RSQLite::SQLITE_RO)
  on.exit(DBI::dbDisconnect(con))
  list(courses = DBI::dbGetQuery(con, "SELECT * FROM courses ORDER BY course"),
       units = DBI::dbGetQuery(con, "SELECT u.*, i.svg AS cartoon_svg,
          i.sha256 AS cartoon_sha256, i.source AS cartoon_source
          FROM units AS u JOIN illustrations AS i ON u.cartoon=i.id ORDER BY course,number"),
       steps = DBI::dbGetQuery(con, "SELECT * FROM steps ORDER BY unit,position"),
       fields = DBI::dbGetQuery(con, "SELECT * FROM fields ORDER BY unit,phase,position"))
}

#' Inspect lessons and digital worksheet fields
#'
#' @param db Optional unmodified course export (0.1.0 through 0.3.0) or
#'   a file listed by [practice_editions()]. Only known checksums are accepted.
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
  if (length(selected) != 1L) stop("Unknown unit.")
  pick_lesson(catalog, info$unit[selected])
}

pick_lesson <- function(catalog, unit) {
  list(info = catalog$units[catalog$units$unit == unit, , drop = FALSE],
       steps = catalog$steps[catalog$steps$unit == unit, , drop = FALSE],
       fields = catalog$fields[catalog$fields$unit == unit, , drop = FALSE])
}
