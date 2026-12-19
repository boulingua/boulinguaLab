#' List or download optional practice editions
#'
#' Each edition contains 20 courses, with German instructions. The texts and
#' assessments are open practice material awaiting linguistic and classroom
#' review. Reading a downloaded file does not require network access.
#'
#' @param code A three-letter collection code returned by practice_editions().
#' @param file A new destination path. Existing files are not replaced.
#' @return A data frame of course collections, languages, source revisions,
#'   SHA-256 checksums and download URLs, or the downloaded path invisibly.
#' @examples
#' head(practice_editions())
#' \dontrun{
#' path <- tempfile(fileext = ".sqlite")
#' download_practice("ele", path)
#' courses(path)
#' run_app(db = path)
#' }
#' @export
practice_editions <- function() {
  editions <- utils::read.delim(asset("extdata", "practice.tsv"), quote = "",
    fileEncoding = "UTF-8", colClasses = "character")
  stopifnot(!anyDuplicated(editions$code), !anyDuplicated(editions$sha256),
    all(grepl("^[a-z]{3}$", editions$code)),
    all(grepl("^[a-f0-9]{40}$", editions$revision)),
    all(grepl("^[a-f0-9]{64}$", editions$sha256)))
  editions$url <- sprintf(
    "https://raw.githubusercontent.com/boulingua/%s/%s/static/lab/%s.sqlite",
    editions$code, editions$revision, editions$code)
  editions
}

#' @rdname practice_editions
#' @export
download_practice <- function(code, file) {
  editions <- practice_editions()
  stopifnot(is.character(code), length(code) == 1L, code %in% editions$code,
            is.character(file), length(file) == 1L, !is.na(file), nzchar(file))
  if (file.exists(file)) stop("Destination already exists.")
  edition <- editions[editions$code == code, ]
  tmp <- tempfile(fileext = ".sqlite")
  on.exit(unlink(tmp))
  status <- utils::download.file(edition$url, tmp, mode = "wb", quiet = TRUE)
  if (status != 0 || !identical(digest::digest(file = tmp, algo = "sha256"), edition$sha256))
    stop("Check the downloaded course edition.")
  if (!file.copy(tmp, file, overwrite = FALSE)) stop("Cannot write the course edition.")
  invisible(file)
}
