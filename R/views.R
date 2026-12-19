#' @importFrom shiny tags
NULL

button <- function(text, action, value = "", class = "", ...) {
  tags$button(type = "button", class = class, 'data-action' = action, 'data-value' = value,
              ..., text)
}

link <- function(text, href) {
  tags$a(href = href, target = "_blank", rel = "noopener noreferrer", text, " \u2197")
}

# Only course Markdown from the hash-checked database reaches this renderer.
prose <- function(text) {
  if (!nzchar(text)) return(NULL)
  text <- gsub("!\\[([^]]+)\\]\\([^)]+\\)", "\\1", text)
  tags$div(class = "prose", shiny::HTML(commonmark::markdown_html(text, extensions = "table")))
}

svg_uri <- function(svg) {
  paste0("data:image/svg+xml;base64,", base64enc::base64encode(charToRaw(enc2utf8(svg))))
}

drawing <- function(info, lang, ui) {
  src <- svg_uri(info$cartoon_svg)
  shiny::tagList(
    tags$button(type = "button", class = "drawing", id = "expand-art", 'aria-haspopup' = "dialog",
      'aria-controls' = "art", title = ui$zoom,
      tags$img(src = src, alt = info$cartoon_alt, lang = lang, 'data-cartoon' = info$cartoon),
      tags$span(class = "zoom", 'aria-label' = ui$expand, "+")),
    tags$dialog(id = "art", 'aria-labelledby' = "art-title",
      tags$div(class = "spread", tags$h2(id = "art-title", lang = lang, info$cartoon_alt),
        tags$button(type = "button", id = "close-art", ui$close)),
      tags$img(src = src, alt = info$cartoon_alt, lang = lang),
      tags$div(class = "links",
        tags$a(href = src, download = paste0("boulingua-", info$cartoon, ".svg"), ui$svg),
        link("CC BY-SA 4.0", "https://creativecommons.org/licenses/by-sa/4.0/"),
        link(paste(ui$motif, info$cartoon), info$cartoon_source))))
}

step_view <- function(text, stimulus) {
  if (!nzchar(stimulus)) return(prose(text))
  pattern <- "!\\[([^]]+)\\]\\(stimulus-place\\.png\\)"
  alt <- regmatches(text, regexec(pattern, text))[[1]][2]
  parts <- strsplit(text, pattern)[[1]]
  shiny::tagList(prose(parts[1]), tags$img(class = "stimulus", src = stimulus,
                                           alt = alt), prose(parts[2]))
}

options_for <- function(values, texts, current) {
  lapply(seq_along(values), function(i) {
    tags$option(value = values[i], selected = if (values[i] == current) "selected", texts[i])
  })
}

side_view <- function(catalog, course, unit, plan, ui) {
  c <- catalog$courses
  lang <- c$lang[c$course == course]
  one <- !duplicated(c$lang)
  choices <- c[c$lang == lang, ]
  labels <- unname(c(de = ui$codeDe, fr = ui$codeFr, en = ui$codeEn)[c$lang[one]])
  labels[is.na(labels)] <- c$language[one][is.na(labels)]
  ordered <- plan[order(plan$number), ]
  done <- sum(plan$completed)
  tags$aside(
    tags$div(class = "chooser",
      tags$label('for' = "lang", ui$courseLang),
      tags$select(id = "lang", 'data-change' = "language",
                  options_for(c$lang[one], labels, lang)),
      tags$label('for' = "course", ui$course),
      tags$select(id = "course", 'data-change' = "course",
                  options_for(choices$course, sub("^Klasse", ui$grade, choices$label), course))),
    tags$div(class = "meter",
      tags$div(class = "spread", tags$strong(ui$units), paste(done, ui$of, nrow(plan))),
      tags$progress(max = nrow(plan), value = done, 'aria-label' = ui$completed)),
    tags$nav(class = "units", 'aria-label' = ui$units,
      lapply(seq_len(nrow(ordered)), function(i) {
        row <- ordered[i, ]
        button(shiny::tagList(tags$span(class = "num", if (row$completed) "\u2713" else sprintf("%02d", i)),
              row$title), "unit", row$unit, if (row$unit == unit) "current" else "",
              'aria-current' = if (row$unit == unit) "step")
      })),
    tags$div(class = "downloads",
      if (lang %in% interfaces) shiny::downloadLink("pack", ui$download),
      shiny::downloadLink("all", if (lang %in% interfaces) ui$all else ui$edition)))
}

field_view <- function(f, history, speech, model, ui = messages("en")) {
  id <- paste0("a", f$field)
  sub <- history[history$field == f$field & history$answer == f$answer &
                   history$spoken == f$spoken, ]
  if (f$kind == "check") {
    return(tags$label(class = "check",
      tags$input(type = "checkbox", 'data-field' = f$field,
                 checked = if (nzchar(f$answer)) "checked"), prose(f$prompt)))
  }
  short <- f$kind %in% c("word", "recall")
  answer <- if (short) {
    tags$input(id = id, dir = "auto", type = "text", 'data-field' = f$field, maxlength = "500", value = f$answer,
               autocomplete = "off", spellcheck = "false")
  } else {
    tags$textarea(id = id, dir = "auto", rows = if (f$kind == "note") 3 else 5, maxlength = "5000",
                  'data-field' = f$field, 'data-spoken' = if (f$spoken) "1" else "0",
                  autocomplete = "off", spellcheck = "false",
                  placeholder = ui$write, f$answer)
  }
  feedback <- sub[nzchar(sub$feedback), ]
  tags$section(class = if (short) "field short" else "field",
    if (f$phase == "practise") prose(f$prompt),
    tags$label('for' = id, dir = 'auto', if (f$phase == "practise") paste(ui$answer, f$position) else if (short) f$prompt else built_in(f$prompt, ui)),
    answer,
    if (!short) tags$div(class = "field-tools",
      if (speech) tags$button(type = "button", 'data-mic' = f$field, ui$speak),
      if (model) button(ui$reviewOne, "review", f$field),
      tags$small(class = "transcript", if (f$spoken) ui$transcript)),
    if (nrow(sub)) tags$div(class = "result",
      if (nrow(feedback)) {
        tags$div(tags$strong(paste(built_in(feedback$source[1], ui), "\u00b7", feedback$score[1], "/ 100")),
                 tags$p(feedback_text(feedback[1, ], ui)))
      } else if (sub$source[1] == "Selbst") paste(ui$self, sub$score[1], "/ 100")
      else ui$submitted))
}

# The optional editions alternate passages in the target language with
# instructions in German. Only the opening passage is read aloud.
practice_text <- function(text, lang, exam = FALSE, ui = NULL) {
  parts <- strsplit(text, "\n\n", fixed = TRUE)[[1]]
  markers <- if (exam) "## Lesetext" else c("**Aus dem Text**", "### Sprachhilfe")
  target <- match(markers, parts) + 1L
  if (!exam) target <- c(1L, target)
  stopifnot(!anyNA(target), all(target <= length(parts)))
  segments <- list()
  start <- 1L
  for (i in target) {
    if (i > start) segments <- c(segments, list(prose(paste(parts[start:(i - 1L)], collapse = "\n\n"))))
    passage <- tags$div(class = "prose passage", lang = lang,
                        dir = if (lang %in% c("ar", "fa")) "rtl" else "ltr", tags$p(parts[i]))
    segments <- c(segments, list(passage))
    if (i == 1L && !is.null(ui) && !exam) {
      segments <- c(segments, list(tags$button(type = "button", id = "read-passage",
        hidden = NA, 'data-start' = ui$readLocal,
        'data-stop' = ui$stopReading, 'data-error' = ui$readError, ui$readLocal)))
    }
    start <- i + 1L
  }
  if (start <= length(parts)) {
    segments <- c(segments, list(prose(paste(parts[start:length(parts)], collapse = "\n\n"))))
  }
  tags$div(lang = "de", segments)
}

unit_view <- function(data, phase, fields, h, plan, lang, speech, model,
                      ui = messages("en"), rating = "") {
  labels <- activity_names(ui)
  info <- data$info
  steps <- data$steps
  pos <- match(phase, steps$phase)
  progress <- plan[plan$unit == info$unit, ]
  can_review <- phase %in% c("practise", "apply", "exam", "words")
  tags$article(
    if (!lang %in% interfaces) tags$div(class = "hint",
      ui$practiceNote, tags$details(tags$summary(ui$editionSources), tags$p(ui$editionMethod))),
    tags$div(class = "mast",
      tags$div(tags$div(class = "kicker", paste(ui$unit, info$number, "\u00b7", info$level)),
        tags$h1(lang = if (lang %in% interfaces) lang else "de", info$title),
        tags$div(class = "links", link(ui$worksheet, info$worksheet),
          link(ui$slides, info$slides), link(ui$coursePage, info$website))),
      drawing(info, lang, ui)),
    tags$nav(class = "phases", 'aria-label' = ui$phases,
      lapply(steps$phase, function(p) button(labels[[p]], "phase", p,
                         if (p == phase) "active" else "", 'aria-current' = if (p == phase) "step"))),
    tags$div(class = "sheet",
      tags$div(class = "spread", tags$h2(labels[[phase]]),
        tags$small(if (progress$completed) ui$finished else
          paste(progress$done, ui$of, progress$total, ui$core))),
      if (phase == "exam") tags$div(class = "hint",
        ui$optional, " ",
        link(ui$original, info$exam_site), " ",
        if (nzchar(info$exam_pdf)) link(ui$examPdf, info$exam_pdf)),
      if (phase %in% c("practise", "apply", "words")) tags$details(
        tags$summary(ui$lookup),
        if (lang %in% interfaces) prose(info$reading) else practice_text(info$reading, lang)),
      if (!lang %in% interfaces && phase %in% c("input", "exam")) {
        practice_text(steps$body[pos], lang, phase == "exam", ui)
      } else {
        tags$div(lang = if (!phase %in% c("words", "recall")) {
          if (lang %in% interfaces) lang else "de"
        }, step_view(lesson_text(steps$body[pos], phase, ui), steps$stimulus[pos]))
      },
      if (phase == "practise") tags$p(class = "hint",
        ui$parts),
      tags$div(class = "fields",
        lapply(seq_len(nrow(fields)), function(i) field_view(fields[i, ], h, speech, model, ui))),
      if (phase == "practise" && any(h$field %in% fields$field)) tags$details(
        tags$summary(ui$solutions), prose(info$solutions)),
      if (can_review && phase != "words") tags$label(class = "rating", ui$confidence,
        tags$select(id = "rating", options_for(c("", "30", "65", "100"),
                    c(ui$noRating, ui$unsure, ui$helped, ui$alone), rating))),
      tags$div(class = "actions",
        button(if (phase == "recall") ui$check else if (can_review) ui$submit else
               ui$save, "submit", class = "primary"),
        if (model && can_review) button(ui$reviewAll, "review", "all"),
        if (pos < nrow(steps) && phase != "reflect") button(
          paste(ui$forward, labels[[steps$phase[pos + 1]]], "\u2192"), "phase", steps$phase[pos + 1], "text"),
        if (phase %in% c("apply", "reflect", "exam", "recall")) {
          if (info$number == nrow(plan)) button(ui$toPlan, "view", "plan", "text")
          else button(ui$nextUnit, "unit", plan$unit[plan$number == info$number + 1], "text")
        }),
      tags$p(class = "help", ui$finishHelp, " ",
             ui$drafts),
      if (!model || !speech) button(ui$setup, "view", "settings", "text"),
      tags$details(class = "refs", tags$summary(ui$sources),
        tags$p("S. Le Boulanger \u00b7 Boulingua \u00b7 ", ui$adapted, " \u00b7 ",
               link("CC BY-SA 4.0", "https://creativecommons.org/licenses/by-sa/4.0/"),
               " \u00b7 ", link(paste(ui$picture, info$cartoon), info$cartoon_source),
               " \u00b7 ", link(ui$source, info$source)), prose(info$refs))))
}

plan_view <- function(plan, history, model, advice, ui) {
  labels <- activity_names(ui)
  plan$action <- built_in(plan$action, ui)
  h <- history[history$unit %in% plan$unit, ]
  recent <- utils::head(h, 50)
  first <- plan[1, ]
  tags$article(class = "sheet plan", tags$h1(ui$yourPlan),
    if (all(plan$completed)) tags$h2(ui$done),
    tags$p(sprintf(ui$summary,
                   sum(plan$completed), nrow(plan), nrow(h))),
    tags$div(class = "recommend",
      tags$h2(first$title), tags$p(paste(first$action, "\u00b7", labels[[first$phase]])),
      button(ui$now, "priority", first$unit, "primary")),
    if (nrow(advice)) tags$div(tags$h2(ui$sessions),
      tags$small(paste(ui$suggested, advice$model, "\u00b7", advice$day)),
      tags$ol(lapply(jsonlite::parse_json(advice$plan), tags$li))),
    if (nzchar(model)) button(ui$schedule, "advice")
    else button(ui$setupPlan, "view", "settings", "text"),
    tags$h2(ui$order),
    tags$p(ui$planHelp),
    lapply(seq_len(nrow(plan)), function(i) {
      p <- plan[i, ]
      tags$div(class = "rowplan",
        button(paste(p$number, p$title, sep = ". "), "priority", p$unit, "text"),
        tags$span(paste(p$action, "\u00b7", labels[[p$phase]])),
        tags$span(if (!is.na(p$score)) paste(p$score, "/ 100 \u00b7", format(p$due, "%d.%m."))
                  else paste(p$done, "/", p$total, ui$sent)))
    }),
    tags$h2(ui$recent),
    if (!nrow(h)) tags$p(ui$empty),
    lapply(seq_len(nrow(recent)), function(i) {
      r <- recent[i, ]
      tags$details(tags$summary(paste(r$stamp, "UTC \u00b7", plan$title[match(r$unit, plan$unit)],
        "\u00b7", labels[[r$phase]], "\u00b7", built_in(r$source, ui), if (r$spoken) paste("\u00b7", ui$spoken),
        if (!is.na(r$score)) paste("\u00b7", r$score, "/ 100"))),
        tags$p(r$answer), tags$p(feedback_text(r, ui)))
    }))
}

settings_view <- function(s, gpu, model, ui) {
  tags$article(class = "sheet settings", tags$h1(ui$settings),
    tags$p(ui$privacy),
    tags$h2(ui$system),
    tags$p(sprintf(ui$hardware, s$cores, s$ram, s$gpu)),
    tags$p(sprintf(ui$threads, s$threads)),
    button(if (gpu) ui$cpu else ui$gpu, "gpu"),
    button(ui$refresh, "refresh", class = "text"),
    tags$h2(ui$mistral),
    tags$p(paste(if (s$online) ui$online else ui$offline, "\u00b7",
                 if (s$client) ui$client else ui$missing)),
    if (!s$online) tags$p(link(ui$install, "https://ollama.com/download"),
      " ", ui$start, " ", Sys.getenv("BOULINGUA_OLLAMA_PORT", "11434"), "."),
    if (!s$client) tags$p(ui$restart, " ", tags$code('install.packages("ollamar")')),
    if (nzchar(s$recommended)) tags$p(ui$recommend, " \u00b7 ", tags$b(s$recommended),
      " (", s$mode[[s$recommended]], ")") else tags$p(ui$low),
    if (s$client && length(s$installed)) tags$label(ui$model,
      tags$select('data-change' = "model", id = "model",
        options_for(c("", s$installed), c(ui$off, paste(s$installed, s$mode[s$installed])), model))),
    if (s$client && s$online) lapply(setdiff(names(model_sizes), s$installed), function(m) {
      if (nzchar(s$mode[[m]])) button(paste(m, ui$pull, model_sizes[[m]], "GB"), "pull", m)
    }),
    tags$p(ui$pullHelp),
    tags$h2(ui$speech),
    if (s$speech) tags$p(ui$ready) else tags$p(
      ui$requires, " ", link("whisper.cpp", "https://github.com/ggml-org/whisper.cpp"),
      " ", ui$speechHelp, " ", tags$code('Sys.setenv(BOULINGUA_WHISPER_MODEL = "/path/ggml-base.bin")')),
    tags$p(ui$recordHelp),
    button(ui$back, "view", "learn", "primary"))
}
