# Run from the repository root with pkgload installed. Uses no personal data.
pkgload::load_all(quiet = TRUE)
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
catalog <- read_catalog(if (length(args)) args[1])
if (length(args) && !catalog$courses$lang[1] %in% interfaces) {
  stopifnot(nrow(catalog$courses) == 20L, nrow(catalog$units) == 240L,
            nrow(catalog$steps) == 1920L, all(table(catalog$units$course) == 12L),
            !anyDuplicated(catalog$fields$field), all(nzchar(catalog$fields$prompt)))
}
con <- open_record(":memory:")
checked <- 0L
for (course in catalog$courses$course) {
  units <- catalog$units$unit[catalog$units$course == course]
  language <- catalog$courses$lang[catalog$courses$course == course]
  plan <- plan_rows(catalog, history_rows(con, catalog), course)
  stopifnot(!any(plan$completed))
  for (id in units) {
    one <- pick_lesson(catalog, id)
    for (phase in one$steps$phase) {
      f <- one$fields[one$fields$phase == phase, ]
      empty <- fetch_drafts(con, f)
      html <- as.character(unit_view(one, phase, empty, data.frame(), plan, language, FALSE, FALSE,
                                     messages(interfaces[1 + checked %% 3])))
      stopifnot(grepl(paste0('data-cartoon="', one$info$cartoon, '"'), html, fixed = TRUE),
                grepl(svg_uri(one$info$cartoon_svg), html, fixed = TRUE),
                grepl('class="stimulus"', html, fixed = TRUE) ==
                  nzchar(one$steps$stimulus[one$steps$phase == phase]),
                length(gregexpr("data-field=", html, fixed = TRUE)[[1]]) == nrow(f),
                grepl("data-field=", html, fixed = TRUE),
                !grepl("-teacher.pdf|<script|<iframe|onerror=|javascript:", html, ignore.case = TRUE))
      if (!language %in% interfaces) {
        stopifnot(grepl('id="read-passage"', html, fixed = TRUE) == (phase == "input"))
        if (phase %in% c("input", "exam")) {
          direction <- if (language %in% c("ar", "fa")) "rtl" else "ltr"
          stopifnot(grepl(sprintf('lang="%s" dir="%s"', language, direction), html, fixed = TRUE))
        }
      }
      if (phase %in% c("practise", "apply")) {
        empty$answer <- paste("Test", f$position)
        submit(con, empty)
      }
      checked <- checked + 1L
    }
  }
  stopifnot(all(plan_rows(catalog, history_rows(con, catalog), course)$completed))
  message("OK ", course)
}
DBI::dbDisconnect(con)
stopifnot(checked == nrow(catalog$steps))
message("Checked ", checked, " views in ", nrow(catalog$units), " units")
