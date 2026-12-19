app_file <- function(name) paste(readLines(asset("app", name), encoding = "UTF-8", warn = FALSE),
                                  collapse = "\n")
uri <- function(name, type) base64enc::dataURI(file = asset("app", name), mime = type)

app_ui <- function() {
  fonts <- vapply(c("regular", "700"), function(style) {
    sprintf("@font-face{font-family:Source; font-weight:%s;src:url(%s) format('woff2')}",
            if (style == "regular") "400" else "700", uri(paste0(style, ".woff2"), "font/woff2"))
  }, character(1))
  tags$div(id = "lab", lang = "en",
    tags$head(tags$title("Boulingua Lab"),
      tags$link(rel = "icon", href = uri("logo.png", "image/png")),
      tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
      tags$style(shiny::HTML(paste(c(fonts, app_file("style.css")), collapse = "\n"))),
      tags$script(shiny::HTML(app_file("app.js")))),
    tags$div(id = "busy", hidden = "hidden", tags$span(role = "status"),
      button("Cancel", "cancel")),
    tags$div(id = "notice", role = "status", 'aria-live' = "polite"),
    shiny::uiOutput("page"))
}

# Run long operations in an isolated R process. Never send DB connections.
job_worker <- function(type, args) {
  tryCatch({
    if (type == "speech") return(list(text = do.call(boulinguaLab::transcribe_answer, args)))
    if (type == "advice") return(list(plan = do.call(boulinguaLab::learning_advice, args)))
    if (type == "pull") return(list(model = do.call(boulinguaLab::install_model, args)))
    list(results = lapply(args, function(x) do.call(boulinguaLab::review_answer, x)))
  }, error = function(e) list(error = "Vorgang fehlgeschlagen. Dienst, Modell und Ressourcen pr\u00fcfen."))
}

review_jobs <- function(fields, data, language, model, gpu, interface = "en") {
  lapply(seq_len(nrow(fields)), function(i) {
    f <- fields[i, ]
    step <- data$steps$body[data$steps$phase == f$phase]
    ui <- messages(interface)
    prompt_text <- if (f$kind == "word" || f$phase == "practise") f$prompt else built_in(f$prompt, ui)
    prompt <- paste(data$info$title, data$info$level, lesson_text(step, f$phase, ui), prompt_text, sep = "\n")
    context <- if (f$phase == "practise") data$info$solutions else ""
    if (f$phase %in% c("practise", "apply", "input", "words")) {
      room <- max(0, min(8000, 13000 - nchar(prompt) - nchar(f$answer)) - nchar(context) - 2)
      context <- paste(context, substr(data$info$reading, 1, room), sep = "\n")
    }
    list(task = prompt, answer = f$answer, language = language, reference = context,
         model = model, spoken = f$spoken, allow_gpu = gpu, feedback_language = interface)
  })
}

parse_fields <- function(fields, answers, spoken) {
  if (!nrow(fields)) return(fields)
  if (length(answers) != nrow(fields) || !setequal(names(answers), fields$field)) stop("Lernansicht wurde ge\u00e4ndert.")
  for (i in seq_len(nrow(fields))) {
    id <- fields$field[i]
    value <- answers[[id]]
    limit <- if (fields$kind[i] %in% c("recall", "word")) 500L else 5000L
    if (!is.character(value) || length(value) != 1L || is.na(value) || nchar(value) > limit ||
        (fields$kind[i] == "check" && !value %in% c("", "ja"))) stop("Eingabe pr\u00fcfen.")
    fields$answer[i] <- value
    fields$spoken[i] <- fields$kind[i] %in% c("note", "answer") && isTRUE(spoken[[id]])
  }
  fields
}

app_server <- function(catalog, progress, db = NULL, interface = NULL) {
  force(interface)
  force(db)
  force(catalog)
  force(progress)
  function(input, output, session) {
    con <- open_record(progress)
    state <- new.env(parent = emptyenv())
    state$interface <- saved_interface(con, interface)
    state$rating <- ""
    state$unit <- catalog$units$unit[1]
    state$phase <- "activate"
    state$view <- "learn"
    state$gpu <- FALSE
    state$model <- ""
    state$speech <- speech_ready(capacity())
    slot <- bookmark_slot(catalog$courses)
    last <- DBI::dbGetQuery(con, "SELECT unit,phase FROM bookmark
      WHERE slot IN (?, 'last') ORDER BY (slot = 'last') LIMIT 1", params = list(slot))
    if (nrow(last) && any(catalog$steps$unit == last$unit & catalog$steps$phase == last$phase)) {
      state$unit <- last$unit
      state$phase <- last$phase
    }
    version <- shiny::reactiveVal(1L)
    send <- function(text, busy = FALSE) {
      msg <- built_in(text, messages(state$interface))
      session$sendCustomMessage("status", list(text = msg, busy = busy))
    }
    advice_key <- function() {
      if (state$interface == "de") course() else paste(course(), state$interface, sep = "@")
    }
    course <- function() catalog$units$course[match(state$unit, catalog$units$unit)]
    current <- function() pick_lesson(catalog, state$unit)
    selection <- function() catalog$courses[catalog$courses$course == course(), ]
    plan <- function(h) plan_rows(catalog, h, course())
    model_check <- function() {
      state$status <- local_status(state$gpu)
      state$speech <- state$status$speech
      if (!state$model %in% state$status$installed) state$model <- ""
    }
    fields <- function() {
      f <- current()$fields
      fetch_drafts(con, f[f$phase == state$phase & state$view == "learn", , drop = FALSE])
    }
    change <- function() {
      bookmark(con, state$unit, state$phase, slot)
      version(shiny::isolate(version()) + 1L)
    }
    output$pack <- shiny::downloadHandler(
      filename = function() paste0(course(), ".sqlite"),
      content = function(file) unpack_course(course(), file), contentType = "application/vnd.sqlite3")
    extra <- !catalog$courses$lang[1] %in% interfaces
    output$all <- shiny::downloadHandler(
      filename = if (extra) paste0(sub("-.*", "", course()), ".sqlite") else "boulingua.sqlite",
      content = function(file) {
        if (!extra) return(unpack_course("boulingua", file))
        path <- catalog_path(db)
        if (!file.copy(path, file, overwrite = FALSE)) stop("Cannot copy course edition.")
      }, contentType = "application/vnd.sqlite3")

    output$page <- shiny::renderUI({
      v <- version()
      ui <- messages(state$interface)
      h <- history_rows(con, catalog)
      p <- plan(h)
      advice <- DBI::dbGetQuery(con, "SELECT * FROM advice WHERE course=? AND latest=? AND day=?",
        params = list(advice_key(), max(c(0, h$id[h$unit %in% p$unit])), as.character(Sys.Date())))
      nav <- c(learn = ui$learn, plan = ui$plan, settings = ui$settings)
      tags$div(id = "screen", lang = state$interface, 'data-version' = v,
        'data-messages' = client_messages(ui), 'data-lang' = selection()$lang,
        tags$header(tags$div(class = "top",
          tags$div(class = "brand", tags$img(src = uri("logo.png", "image/png"), alt = ""),
                   "Boulingua Lab"),
          tags$nav('aria-label' = ui$main,
            lapply(names(nav), function(x) button(nav[[x]], "view", x,
              if (state$view == x) "active" else "", 'aria-current' = if (state$view == x) "page"))),
          interface_control(state$interface, ui),
          tags$span(id = "saved", ui$saved, role = "status"))),
        tags$div(class = "workspace",
          side_view(catalog, course(), state$unit, p, ui),
          tags$main(id = "content", tabindex = "-1", switch(state$view,
            learn = unit_view(current(), state$phase, fields(), h, p, selection()$lang,
                              state$speech && !extra, nzchar(state$model), ui, state$rating),
            plan = plan_view(p, h, state$model, advice, ui),
            settings = settings_view(state$status, state$gpu, state$model, ui)))),
        tags$footer("Boulingua \u00b7 S. Le Boulanger \u00b7 ", link("CC BY-SA 4.0",
          "https://creativecommons.org/licenses/by-sa/4.0/")))
    })

    cleanup <- function() {
      if (!is.null(state$job) && state$job$is_alive()) state$job$kill_tree()
      state$job <- NULL
      if (!is.null(state$wav)) unlink(state$wav)
      state$wav <- NULL
    }
    session$onSessionEnded(function() {
      cleanup()
      DBI::dbDisconnect(con)
    })

    start <- function(type, args, msg, success) {
      worker <- callr::r_bg(job_worker, list(type, args), supervise = TRUE, stdout = "|", stderr = "|")
      state$job <- worker
      send(msg, TRUE)
      poll <- function() {
        if (!identical(state$job, worker)) return()
        if (worker$is_alive()) return(later::later(poll, 0.4))
        result <- tryCatch(worker$get_result(), error = function(e) list(error = "Lokaler Dienst beendet."))
        cleanup()
        if (!is.null(result$error)) return(send(result$error))
        tryCatch(success(result), error = function(e) send("Ergebnis konnte nicht gespeichert werden."))
      }
      later::later(poll, 0.4)
    }

    handle <- function(ev) {
      act <- ev$action
      value <- ev$value
      if (!is.null(state$job)) {
        if (act == "cancel") {
          cleanup()
          send("Abgebrochen. Bereits \u00fcbertragene Modelldaten k\u00f6nnen in Ollama verbleiben.")
        }
        return()
      }
      if (!identical(as.integer(ev$version), version())) return()
      f <- parse_fields(fields(), ev$answers, ev$spoken)
      if (nrow(f)) {
        save_drafts(con, f)
        session$sendCustomMessage("saved", list(revision = ev$revision))
      }
      if (act == "save") return()
      if (act == "interface") {
        if (!is.character(value) || length(value) != 1L || !value %in% interfaces) return()
        DBI::dbExecute(con, "INSERT OR REPLACE INTO bookmark VALUES ('interface',?,'')",
                       params = list(value))
        state$interface <- value
        state$rating <- if (isTRUE(ev$rating %in% c("30", "65", "100"))) ev$rating else ""
        return(change())
      }
      state$rating <- ""
      if (act == "submit") {
        score <- if (ev$rating %in% c("30", "65", "100")) as.numeric(ev$rating) else NA_real_
        submit(con, f, score)
        send("Gespeichert. Du kannst deine Antworten weiter bearbeiten.")
      } else if (act == "advice" && state$view == "plan" && nzchar(state$model)) {
        h <- history_rows(con, catalog)
        latest <- max(c(0, h$id[h$unit %in% plan(h)$unit]))
        args <- list(course = course(), progress = progress, db = db, model = state$model,
                     allow_gpu = state$gpu, feedback_language = state$interface)
        return(start("advice", args, "Mistral plant drei \u00dcbungstermine \u2026", function(res) {
          DBI::dbExecute(con, "INSERT OR REPLACE INTO advice VALUES (?,?,?,?,?)",
            params = list(advice_key(), latest, as.character(Sys.Date()), state$model,
                          as.character(jsonlite::toJSON(res$plan))))
          send("Empfehlung gespeichert.")
          change()
        }))
      } else if (act == "review") {
        if (!nzchar(state$model)) stop("Bitte ein Modell ausw\u00e4hlen.")
        entries <- f[nzchar(trimws(f$answer)) & f$kind != "check" &
                       (value == "all" | f$field == value), , drop = FALSE]
        if (!nrow(entries)) stop("Bitte zuerst eine Antwort eingeben.")
        args <- review_jobs(entries, current(), selection()$language, state$model, state$gpu, state$interface)
        return(start("review", args, messages(state$interface)$reviewing,
          function(res) {
            DBI::dbWithTransaction(con, {
              for (i in seq_along(res$results)) {
                r <- res$results[[i]]
                a <- entries[i, ]
                text <- paste(r$correction, r$feedback, paste(messages(state$interface)$nextStep, "\u00b7", r$next_step), sep = "\n\n")
                attempt(con, a$field, a$answer, a$spoken, r$model, r$score, text)
              }
            })
            send("Lokale R\u00fcckmeldung gespeichert. Bitte pr\u00fcfe die Vorschl\u00e4ge.")
            change()
          }))
      } else if (act == "speech") {
        if (!value %in% f$field[f$kind %in% c("note", "answer")] ||
            extra || !state$speech || nchar(ev$audio) > 2570000L) stop("Aufnahme pr\u00fcfen.")
        state$wav <- tempfile(fileext = ".wav")
        writeBin(base64enc::base64decode(ev$audio), state$wav)
        return(start("speech", list(wav = state$wav, lang = selection()$lang),
          "Aufnahme wird lokal in Text umgewandelt \u2026", function(res) {
            send("Transkript pr\u00fcfen und bei Bedarf anpassen.")
            session$sendCustomMessage("transcript", list(field = value, text = res$text))
          }))
      } else if (act == "pull" && state$view == "settings") {
        if (!value %in% names(model_sizes)) stop("Modell pr\u00fcfen.")
        return(start("pull", list(model = value, allow_gpu = state$gpu), "Ollama l\u00e4dt das Modell \u2026",
          function(res) {
            model_check()
            if (res$model %in% state$status$installed) state$model <- res$model
            send("Modell installiert.")
            change()
          }))
      } else if (act == "model" && value %in% c("", state$status$installed)) {
        state$model <- value
      } else if (act %in% c("refresh", "gpu") && state$view == "settings") {
        if (act == "gpu") state$gpu <- !state$gpu
        model_check()
      } else if (act == "view" && value %in% c("learn", "plan", "settings")) {
        state$view <- value
        if (value == "settings") model_check()
      } else if (act == "phase" && value %in% current()$steps$phase) {
        state$phase <- value
      } else if (act %in% c("course", "language", "unit", "priority")) {
        if (act == "language") {
          value <- catalog$courses$course[match(value, catalog$courses$lang)]
        }
        if (act %in% c("course", "language")) {
          value <- catalog$units$unit[match(value, catalog$units$course)]
        }
        if (!value %in% catalog$units$unit) stop("Kursauswahl pr\u00fcfen.")
        state$view <- "learn"
        state$unit <- value
        state$phase <- "activate"
        if (act == "priority") {
          p <- plan(history_rows(con, catalog))
          state$phase <- p$phase[match(value, p$unit)]
        }
      } else return()
      change()
    }
    shiny::observeEvent(input$event, {
      tryCatch(handle(input$event), error = function(e) {
        if (is.null(state$job)) cleanup()
        send(conditionMessage(e))
      })
    })
  }
}

#' Launch the local Boulingua study application
#'
#' @param db Optional unmodified course export (0.1.0 through 0.3.0) or
#'   a file listed by [practice_editions()]. Only known checksums are accepted.
#' @param progress Path to a separate private learning record.
#' @param interface Optional initial interface language, "en", "de" or "fr".
#'   With NULL the last slider choice for the progress file is used, or English
#'   on first use. This is independent of the language being studied.
#' @param port Optional local HTTP port.
#' @param launch.browser Open a web browser when starting the application.
#' @return Starts a Shiny application on the loopback interface until stopped.
#' @examples
#' if (interactive()) run_app()
#' @export
run_app <- function(db = NULL, progress = progress_path(), port = NULL,
                    launch.browser = interactive(), interface = NULL) {
  if (!is.null(interface)) messages(interface)
  if (!is.null(db)) db <- catalog_path(db)
  data <- read_catalog(db)
  app <- shiny::shinyApp(ui = app_ui(), server = app_server(data, progress, db, interface))
  shiny::runApp(app, host = "127.0.0.1", port = port, launch.browser = launch.browser)
}
