# Run from the repository root with this package and themakR installed.
pkgdown::build_site(install = FALSE, new_process = FALSE)
dir.create("site/images", showWarnings = FALSE)
stopifnot(file.copy(file.path("docs", c("learn.png", "worksheet.png")), "site/images",
                    overwrite = TRUE))
# The shared template links to the template author's GitHub organisation.
for (page in list.files("site", "[.]html$", full.names = TRUE, recursive = TRUE)) {
  html <- readLines(page, warn = FALSE, encoding = "UTF-8")
  html <- gsub('href="https://github.com/CTTIR"', 'href="https://github.com/boulingua"',
               html, fixed = TRUE)
  html <- sub('is part of the <a href="https://cttir.github.io/website/"[^>]*>CTTIR</a> suite',
              'is part of <a href="https://boulingua.github.io/website/">Boulingua</a>', html)
  if (page == "site/index.html") {
    html <- gsub("https://raw.githubusercontent.com/boulingua/boulinguaLab/main/docs/",
                 "images/", html, fixed = TRUE)
  }
  for (locale in c("de", "fr")) {
    if (endsWith(page, paste0("getting-started-", locale, ".html"))) {
      html <- sub('<html lang="en"', paste0('<html lang="', locale, '"'), html, fixed = TRUE)
    }
  }
  writeLines(html, page, useBytes = TRUE)
}
stopifnot(all(file.exists(file.path("site/articles", paste0("getting-started",
                                                            c("", "-de", "-fr"), ".html")))))
