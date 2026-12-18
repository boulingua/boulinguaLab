# How Boulingua Lab works

## Teaching data

The compiler reads the pinned course revisions and their material links. Each unit refers to one credited SVG. A separate French assessment also carries its own visual prompt. In the packaged archive, the full SQLite catalogue comes first, followed by one database per course. `SIZES` records byte counts in the order of `SHA256SUMS`. Sharing the XZ dictionary keeps the archive small.

On first use the package decompresses the archive in memory. It verifies the requested database before writing it and opens the course copy read-only. Exports never contain learner tables. A selected external file supplies a verified course identity. The app reads the current packaged edition for that identity. It leaves external SQLite files and their journals untouched.

## Learning record

Each learner needs a separate local progress database. Its four tables hold drafts, attempts, saved recommendations and bookmarks. The interface preference uses its own bookmark slot. A previous installation's default learning record is recognised if the new path is empty. The app leaves the file in place.

Field identifiers incorporate the unit, phase, position, instructions, task, expected word and, where applicable, the answer guide. A change to a task creates a new identifier. Attempts from unrelated courses stay in the file but are excluded from the current view.

The browser sends the current field values with each navigation event. A version check rejects stale events. Switching the interface saves the draft and keeps the selected activity. Submitting records a new attempt. A later edit leaves earlier submissions in the history.

## Practice order

Every submitted Practise and Apply field contributes to completion. The most recent scored attempt for each field contributes to the score. Scores are averaged within each activity before the activities are averaged. A long word quiz therefore has the same weight as a shorter scored activity.

The lowest activity average determines the next review. Below 60 points the delay is one day, from 60 through 84 it is three days, and from 85 it is seven days. The plan presents due reviews first, then unfinished units, new units and completed work. Self-ratings, word quizzes and model responses have different limitations. None constitutes a formal grade.

## Optional services

Shiny listens on the loopback interface. Local feedback, transcription and model downloads use separate R processes. They receive the current task data or a course summary. The session owns the progress connection and records completed results. Closing the session stops its outstanding worker. Advice is cached by course, interface language, day and latest attempt.

See [local setup](local.md) for microphone access, resource thresholds and data retention.
