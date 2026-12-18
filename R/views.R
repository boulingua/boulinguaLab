#' @importFrom shiny tags
NULL

labels <- c(activate = "Einstieg", input = "Lesen", words = "Wortschatz",
            practise = "\u00dcben", apply = "Anwenden", reflect = "R\u00fcckblick",
            exam = "Pr\u00fcfungs\u00fcbung", recall = "Worttest")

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

drawing <- function(info, lang) {
  src <- svg_uri(info$cartoon_svg)
  shiny::tagList(
    tags$button(type = "button", class = "drawing", id = "expand-art", 'aria-haspopup' = "dialog",
      'aria-controls' = "art", title = "Bild vergr\u00f6\u00dfern",
      tags$img(src = src, alt = info$cartoon_alt, lang = lang, 'data-cartoon' = info$cartoon),
      tags$span(class = "zoom", 'aria-label' = "Vergr\u00f6\u00dfern", "+")),
    tags$dialog(id = "art", 'aria-labelledby' = "art-title",
      tags$div(class = "spread", tags$h2(id = "art-title", lang = lang, info$cartoon_alt),
        tags$button(type = "button", id = "close-art", "Schlie\u00dfen")),
      tags$img(src = src, alt = info$cartoon_alt, lang = lang),
      tags$div(class = "links",
        tags$a(href = src, download = paste0("boulingua-", info$cartoon, ".svg"), "SVG speichern"),
        link("CC BY-SA 4.0", "https://creativecommons.org/licenses/by-sa/4.0/"),
        link(paste("Motiv", info$cartoon), info$cartoon_source))))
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

side_view <- function(catalog, course, unit, plan) {
  c <- catalog$courses
  lang <- c$lang[c$course == course]
  one <- !duplicated(c$lang)
  choices <- c[c$lang == lang, ]
  ordered <- plan[order(plan$number), ]
  done <- sum(plan$completed)
  tags$aside(
    tags$div(class = "chooser",
      tags$label('for' = "lang", "Sprache"),
      tags$select(id = "lang", 'data-change' = "language",
                  options_for(c$lang[one], c$language[one], lang)),
      tags$label('for' = "course", "Kurs"),
      tags$select(id = "course", 'data-change' = "course",
                  options_for(choices$course, choices$label, course))),
    tags$div(class = "meter",
      tags$div(class = "spread", tags$strong("Einheiten"), paste(done, "von", nrow(plan))),
      tags$progress(max = nrow(plan), value = done, 'aria-label' = "Abgeschlossene Einheiten")),
    tags$nav(class = "units", 'aria-label' = "Einheiten",
      lapply(seq_len(nrow(ordered)), function(i) {
        row <- ordered[i, ]
        button(shiny::tagList(tags$span(class = "num", if (row$completed) "\u2713" else sprintf("%02d", i)),
              row$title), "unit", row$unit, if (row$unit == unit) "current" else "",
              'aria-current' = if (row$unit == unit) "step")
      })),
    tags$div(class = "downloads",
      shiny::downloadLink("pack", "Kurs als SQLite laden \u2193"),
      shiny::downloadLink("all", "Alle 33 Kurse laden \u2193")))
}

field_view <- function(f, history, speech, model) {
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
    tags$input(id = id, type = "text", 'data-field' = f$field, maxlength = "500", value = f$answer,
               autocomplete = "off", spellcheck = "false")
  } else {
    tags$textarea(id = id, rows = if (f$kind == "note") 3 else 5, maxlength = "5000",
                  'data-field' = f$field, 'data-spoken' = if (f$spoken) "1" else "0",
                  placeholder = "Hier schreiben \u2026", f$answer)
  }
  feedback <- sub[nzchar(sub$feedback), ]
  tags$section(class = if (short) "field short" else "field",
    if (f$phase == "practise") prose(f$prompt),
    tags$label('for' = id, if (f$phase == "practise") paste("Antwort", f$position) else f$prompt),
    answer,
    if (!short) tags$div(class = "field-tools",
      if (speech) tags$button(type = "button", 'data-mic' = f$field, "Antwort sprechen"),
      if (model) button("Einzeln korrigieren", "review", f$field),
      tags$small(class = "transcript", if (f$spoken) "Transkript vor der Abgabe pr\u00fcfen.")),
    if (nrow(sub)) tags$div(class = "result",
      if (nrow(feedback)) {
        tags$div(tags$strong(paste(feedback$source[1], "\u00b7", feedback$score[1], "/ 100")),
                 tags$p(feedback$feedback[1]))
      } else if (sub$source[1] == "Selbst") paste("Selbsteinsch\u00e4tzung", sub$score[1], "/ 100")
      else "Abgegeben \u2713"))
}

unit_view <- function(data, phase, fields, h, plan, lang, speech, model) {
  info <- data$info
  steps <- data$steps
  pos <- match(phase, steps$phase)
  progress <- plan[plan$unit == info$unit, ]
  can_review <- phase %in% c("practise", "apply", "exam", "words")
  tags$article(
    tags$div(class = "mast",
      tags$div(tags$div(class = "kicker", paste("Einheit", info$number, "\u00b7", info$level)),
        tags$h1(info$title),
        tags$div(class = "links", link("Lernblatt PDF", info$worksheet),
          link("Folien PDF", info$slides), link("Kursseite", info$website))),
      drawing(info, lang)),
    tags$nav(class = "phases", 'aria-label' = "Lernphasen",
      lapply(steps$phase, function(p) button(labels[[p]], "phase", p,
                         if (p == phase) "active" else "", 'aria-current' = if (p == phase) "step"))),
    tags$div(class = "sheet",
      tags$div(class = "spread", tags$h2(labels[[phase]]),
        tags$small(if (progress$completed) "Einheit abgeschlossen \u2713" else
          paste(progress$done, "von", progress$total, "Kernaufgaben abgegeben"))),
      if (phase == "exam") tags$div(class = "hint",
        "Freiwillige \u00dcbung. F\u00fcr H\u00f6r- und Partneraufgaben kann eine zweite Person n\u00f6tig sein. ",
        link("Aufgaben im Original", info$exam_site), " ",
        if (nzchar(info$exam_pdf)) link("\u00dcbungsblatt PDF", info$exam_pdf)),
      if (phase %in% c("practise", "apply", "words")) tags$details(
        tags$summary("Lesetext und Beispiele nachschlagen"), prose(info$reading)),
      tags$div(lang = lang, step_view(steps$body[pos], steps$stimulus[pos])),
      if (phase == "practise") tags$p(class = "hint",
        "Schreibe die Teilantworten pro Aufgabe in ein Feld. Nummeriere sie wie auf dem Lernblatt."),
      tags$div(class = "fields",
        lapply(seq_len(nrow(fields)), function(i) field_view(fields[i, ], h, speech, model))),
      if (phase == "practise" && any(h$field %in% fields$field)) tags$details(
        tags$summary("L\u00f6sungshinweise zum Vergleichen"), prose(info$solutions)),
      if (can_review && phase != "words") tags$label(class = "rating", "Wie sicher bist du?",
        tags$select(id = "rating", options_for(c("", "30", "65", "100"),
                    c("Ohne Einsch\u00e4tzung", "Noch unsicher", "Mit Hilfe", "Selbstst\u00e4ndig"), ""))),
      tags$div(class = "actions",
        button(if (phase == "recall") "W\u00f6rter pr\u00fcfen" else if (can_review) "Antworten abgeben" else
               "Eintrag speichern", "submit", class = "primary"),
        if (model && can_review) button("Ausgef\u00fcllte Felder korrigieren", "review", "all"),
        if (pos < nrow(steps) && phase != "reflect") button(
          paste("Weiter zu", labels[[steps$phase[pos + 1]]], "\u2192"), "phase", steps$phase[pos + 1], "text"),
        if (phase %in% c("apply", "reflect", "exam", "recall")) {
          if (info$number == nrow(plan)) button("Zum Lernplan \u2192", "view", "plan", "text")
          else button("N\u00e4chste Einheit \u2192", "unit", plan$unit[plan$number == info$number + 1], "text")
        }),
      tags$p(class = "help", "F\u00fcr den Abschluss alle Aufgaben unter \u201e\u00dcben\u201c und \u201eAnwenden\u201c abgeben. ",
             "Entw\u00fcrfe bleiben auf diesem Ger\u00e4t. Du kannst Namen und Orte erfinden."),
      if (!model || !speech) button("Spracherkennung und Korrektur einrichten", "view", "settings", "text"),
      tags$details(class = "refs", tags$summary("Quellen und Lizenz"),
        tags$p("S. Le Boulanger \u00b7 Boulingua \u00b7 F\u00fcr digitale Formulare bearbeitet \u00b7 ",
               link("CC BY-SA 4.0", "https://creativecommons.org/licenses/by-sa/4.0/"),
               " \u00b7 ", link(paste("Zeichnung", info$cartoon), info$cartoon_source),
               " \u00b7 ", link("Quellfassung", info$source)), prose(info$refs))))
}

plan_view <- function(plan, history, model, advice) {
  h <- history[history$unit %in% plan$unit, ]
  recent <- utils::head(h, 50)
  first <- plan[1, ]
  tags$article(class = "sheet plan", tags$h1("Dein Lernplan"),
    if (all(plan$completed)) tags$h2("Kurs abgeschlossen! Alle Kernaufgaben sind abgegeben."),
    tags$p(sprintf("%d von %d Einheiten abgeschlossen \u00b7 %d gespeicherte Antworten",
                   sum(plan$completed), nrow(plan), nrow(h))),
    tags$div(class = "recommend",
      tags$h2(first$title), tags$p(paste(first$action, "\u00b7", labels[[first$phase]])),
      button("Jetzt \u00fcben", "priority", first$unit, "primary")),
    if (nrow(advice)) tags$div(tags$h2("Drei \u00dcbungstermine"),
      tags$small(paste("Vorschlag von", advice$model, "\u00b7", advice$day)),
      tags$ol(lapply(jsonlite::parse_json(advice$plan), tags$li))),
    if (nzchar(model)) button("Drei Termine mit Mistral planen", "advice")
    else button("Mistral f\u00fcr Lerntipps einrichten", "view", "settings", "text"),
    tags$h2("Reihenfolge und Wiederholung"),
    tags$p("F\u00e4llige Wiederholungen und begonnene Einheiten kommen zuerst. Der \u00dcbungswert mittelt die ",
           "letzten Einsch\u00e4tzungen je Feld und dann je Phase. Je nach schw\u00e4chster Phase folgt die ",
           "Wiederholung nach einem, drei oder sieben Tagen. Die Werte sind keine Pr\u00fcfungsnoten."),
    lapply(seq_len(nrow(plan)), function(i) {
      p <- plan[i, ]
      tags$div(class = "rowplan",
        button(paste(p$number, p$title, sep = ". "), "priority", p$unit, "text"),
        tags$span(paste(p$action, "\u00b7", labels[[p$phase]])),
        tags$span(if (!is.na(p$score)) paste(p$score, "/ 100 \u00b7", format(p$due, "%d.%m."))
                  else paste(p$done, "/", p$total, "abgegeben")))
    }),
    tags$h2("Letzte Antworten"),
    if (!nrow(h)) tags$p("Hier erscheinen deine Abgaben und R\u00fcckmeldungen."),
    lapply(seq_len(nrow(recent)), function(i) {
      r <- recent[i, ]
      tags$details(tags$summary(paste(r$stamp, "UTC \u00b7", plan$title[match(r$unit, plan$unit)],
        "\u00b7", labels[[r$phase]], "\u00b7", r$source, if (r$spoken) "\u00b7 gesprochen",
        if (!is.na(r$score)) paste("\u00b7", r$score, "/ 100"))),
        tags$p(r$answer), tags$p(r$feedback))
    }))
}

settings_view <- function(s, gpu, model) {
  tags$article(class = "sheet settings", tags$h1("Lokale Modelle"),
    tags$p("Die Kurse funktionieren auch ohne Zusatzdienste. Die App speichert Antworten und ",
      "R\u00fcckmeldungen in einer eigenen SQLite-Datei f\u00fcr dieses Benutzerkonto."),
    tags$h2("System"),
    tags$p(sprintf("%d CPU-Kerne \u00b7 %.1f GiB RAM verf\u00fcgbar \u00b7 %.1f GiB freier erkannter GPU-Speicher",
                   s$cores, s$ram, s$gpu)),
    tags$p("Maximal ", s$threads, " Threads. Die GPU-Sch\u00e4tzung nutzt nvidia-smi. ",
      "Bei unbekannter oder knapper Kapazit\u00e4t bleibt die CPU-Option oder das manuelle \u00dcben."),
    button(if (gpu) "Nur CPU verwenden" else "GPU bei ausreichendem Speicher zulassen", "gpu"),
    button("Neu pr\u00fcfen", "refresh", class = "text"),
    tags$h2("Korrektur mit Mistral"),
    tags$p(paste(if (s$online) "Ollama erreichbar" else "Ollama nicht erreichbar", "\u00b7",
                 if (s$client) "ollamar vorhanden" else "ollamar fehlt")),
    if (!s$online) tags$p(link("Ollama installieren", "https://ollama.com/download"),
      " und den lokalen Dienst starten. Port ", Sys.getenv("BOULINGUA_OLLAMA_PORT", "11434"), "."),
    if (!s$client) tags$p("In R ausf\u00fchren und die App neu starten. ",
      tags$code('install.packages("ollamar")')),
    if (nzchar(s$recommended)) tags$p("Empfehlung f\u00fcr dieses Ger\u00e4t \u00b7 ", tags$b(s$recommended),
      " (", s$mode[[s$recommended]], ")") else tags$p("Aktuell zu wenig freie Ressourcen."),
    if (s$client && length(s$installed)) tags$label("Modell f\u00fcr diese Sitzung",
      tags$select('data-change' = "model", id = "model",
        options_for(c("", s$installed), c("Aus", paste(s$installed, s$mode[s$installed])), model))),
    if (s$client && s$online) lapply(setdiff(names(model_sizes), s$installed), function(m) {
      if (nzchar(s$mode[[m]])) button(paste(m, "laden \u00b7 ca.", model_sizes[[m]], "GB"), "pull", m)
    }),
    tags$p("Der Download ben\u00f6tigt Internet und freien Platz im Ollama-Modellordner. ",
      "Korrekturen laufen \u00fcber den lokalen Dienst und k\u00f6nnen fehlerhaft sein. ",
      "Nur nach einem Klick erh\u00e4lt das Modell Aufgabe, Kontext und Antwort."),
    tags$h2("Gesprochene Antworten"),
    if (s$speech) tags$p("whisper-cli ist bereit. Mit \u201eAntwort sprechen\u201c aufnehmen, stoppen und ",
      "das Transkript vor der Korrektur pr\u00fcfen.") else tags$p(
      "Ben\u00f6tigt ", link("whisper.cpp", "https://github.com/ggml-org/whisper.cpp"),
      " mit whisper-cli im Suchpfad, ein mehrsprachiges Modell und ausreichend freien RAM. ",
      "Vor dem App-Start in R setzen ", tags$code('Sys.setenv(BOULINGUA_WHISPER_MODEL = "/pfad/ggml-base.bin")')),
    tags$p("Bis zu 60 Sekunden je Aufnahme. Das Mikrofon wird erst per Klick aktiv. Die Tondatei ",
           "wird nach der lokalen Transkription gel\u00f6scht. Bewertet wird der Text, nicht die Aussprache."),
    button("Zur\u00fcck zum Kurs", "view", "learn", "primary"))
}
