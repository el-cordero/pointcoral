#' Edit points in a project
#'
#' Each change is saved at once and recorded in
#' `4_quality_check/edit_history.csv` with the old value, the new value, the
#' time, and the reason. `undo_edit()` reverses the latest change, and can be
#' repeated. Labels and positions from the original file are always kept in
#' `raw_label`, `x_px_orig`, and `y_px_orig`.
#'
#' @section When to move points:
#' Cover estimates rely on where the points fell. Move points only when they do
#' not sit where they were placed, for example because the photo was cropped
#' after it was annotated. If the position is right and the label is wrong,
#' change the label. A reason is required so that others can judge the change.
#'
#' @param project A project.
#' @param image_id Photo.
#' @param point_id Points to change.
#' @param x,y New pixel positions, counted from 0.
#' @param dx,dy Pixels to move every point of the photo right and down.
#' @param label New label.
#' @param flagged Whether the points need another look.
#' @param note Condition or comment, such as a disease code.
#' @param reason Why the change was made.
#'
#' @return The project.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Edit_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' project <- relabel_points(project, "H_211_E_U-1", 1:2, "S", reason = "Checked by EC")
#' project <- shift_points(project, "H_211_E_U-1", dx = 4, dy = 0, reason = "Photo was cropped")
#' project <- undo_edit(project)
#' project$history[c("edit_id", "action", "reason", "undone")] |> unique()
move_points <- function(project, image_id, point_id, x, y, reason) {
  pc_need_reason(reason)
  pc_edit(project, "move", image_id, point_id, new_x = x, new_y = y, reason = reason)
}

#' @rdname move_points
#' @export
shift_points <- function(project, image_id, dx, dy, reason) {
  pc_need_reason(reason)
  p <- project$points[project$points$image_id == image_id & !is.na(project$points$x_px), ]
  size <- project$photos[match(image_id, project$photos$image_id), ]
  nx <- p$x_px + round(dx)
  ny <- p$y_px + round(dy)
  out <- sum(nx < 0 | ny < 0 | nx >= size$image_width | ny >= size$image_height, na.rm = TRUE)
  if (out > 0L) {
    cli::cli_warn("{out} point{?s} now fall{?s/} outside the photo.")
  }
  pc_edit(project, "shift", image_id, p$point_id, new_x = nx, new_y = ny, reason = reason)
}

#' @rdname move_points
#' @export
relabel_points <- function(project, image_id, point_id, label, reason = NA_character_) {
  pc_edit(project, "relabel", image_id, point_id, new_label = label, reason = reason)
}

#' @rdname move_points
#' @export
flag_points <- function(project, image_id, point_id, flagged = TRUE, note = NULL, reason = NA_character_) {
  pc_edit(project, if (isTRUE(flagged)) "flag" else "unflag", image_id, point_id, new_flag = flagged, new_note = note, reason = reason)
}

#' @rdname move_points
#' @export
note_points <- function(project, image_id, point_id, note) {
  pc_edit(project, "note", image_id, point_id, new_note = note)
}

pc_need_reason <- function(reason) {
  if (missing(reason) || length(reason) != 1L || is.na(reason) || !nzchar(trimws(reason))) {
    cli::cli_abort("Give a {.arg reason} for moving points. It is saved with the edit history.")
  }
}

pc_edit <- function(project, action, image_id, point_id, new_x = NULL, new_y = NULL,
                    new_label = NULL, new_note = NULL, new_flag = NULL, reason = NA_character_) {
  p <- project$points
  at <- match(paste(image_id, point_id, sep = "\r"), paste(p$image_id, p$point_id, sep = "\r"))
  if (length(at) == 0L || anyNA(at)) {
    cli::cli_abort("Photo {.val {image_id}} has no point {.val {point_id[is.na(at)]}}.")
  }
  n <- length(at)
  fill <- function(v, old) if (is.null(v)) old else rep_len(v, n)
  row <- tibble::tibble(
    edit_id = max(0L, project$history$edit_id) + 1L,
    time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    user = unname(Sys.info()[["user"]]), action = action,
    image_id = image_id, point_id = as.integer(point_id),
    old_x = p$x_px[at], old_y = p$y_px[at],
    new_x = as.integer(round(fill(new_x, p$x_px[at]))),
    new_y = as.integer(round(fill(new_y, p$y_px[at]))),
    old_label = p$label[at], new_label = as.character(fill(new_label, p$label[at])),
    old_note = p$note[at], new_note = as.character(fill(new_note, p$note[at])),
    old_flag = p$flagged[at], new_flag = as.logical(fill(new_flag, p$flagged[at])),
    reason = as.character(reason), undone = FALSE
  )
  if (action %in% c("move", "shift") && anyNA(c(row$new_x, row$new_y))) {
    cli::cli_abort("New positions cannot be missing.")
  }
  project$points <- pc_apply_rows(p, row, forward = TRUE)
  project$history <- dplyr::bind_rows(project$history, row)
  if (!is.null(new_label)) project$labels <- pc_add_missing_labels(project$labels, new_label)
  pc_save(project, c("points", "history", if (!is.null(new_label)) "labels"))
  project
}

pc_apply_rows <- function(points, rows, forward = TRUE) {
  at <- match(paste(rows$image_id, rows$point_id, sep = "\r"), paste(points$image_id, points$point_id, sep = "\r"))
  rows <- rows[!is.na(at), ]
  at <- at[!is.na(at)]
  side <- if (forward) "new_" else "old_"
  get <- function(f) rows[[paste0(side, f)]]
  first <- !points$moved[at]
  shifts <- rows$action %in% c("move", "shift")
  save <- at[first & shifts & forward]
  points$x_px_orig[save] <- points$x_px[save]
  points$y_px_orig[save] <- points$y_px[save]
  points$x_px[at] <- get("x")
  points$y_px[at] <- get("y")
  points$label[at] <- get("label")
  points$note[at] <- get("note")
  points$flagged[at] <- get("flag")
  points$moved[at] <- !is.na(points$x_px_orig[at]) &
    (points$x_px[at] != points$x_px_orig[at] | points$y_px[at] != points$y_px_orig[at])
  points
}

#' @rdname move_points
#' @export
undo_edit <- function(project) {
  live <- project$history$edit_id[!project$history$undone]
  if (length(live) == 0L) {
    cli::cli_inform("There is nothing to undo.")
    return(project)
  }
  rows <- project$history$edit_id == max(live) & !project$history$undone
  project$points <- pc_apply_rows(project$points, project$history[rows, ], forward = FALSE)
  project$history$undone[rows] <- TRUE
  pc_save(project, c("points", "history"))
  project
}

#' Mark photos as reviewed
#'
#' @param project A project.
#' @param image_id Photos.
#' @param reviewed `TRUE` or `FALSE`.
#'
#' @return The project.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Review_Example"))
#' project <- add_photos(project, system.file("extdata", package = "pointcoral"))
#' project <- mark_reviewed(project, "H_211_E_U-1")
mark_reviewed <- function(project, image_id, reviewed = TRUE) {
  at <- match(image_id, project$photos$image_id)
  if (anyNA(at)) cli::cli_abort("Not in this project: {.val {image_id[is.na(at)]}}.")
  project$photos$reviewed[at] <- reviewed
  pc_save(project, "photos")
  project
}

#' Place new points on photos
#'
#' Places points for labeling from scratch. The four layouts are the ones CPCe
#' offers. The seed is saved in the project settings so the same layout can be
#' made again.
#'
#' @param project A project.
#' @param n Points per photo. For `"stratified"`, points per cell.
#' @param layout `"random"`, `"stratified"` (random within each cell of a grid),
#'   `"grid"` (fills the area evenly), or `"square"` (equal spacing both ways).
#' @param rows,columns Grid size for `"stratified"` and `"grid"`. For
#'   `"square"`, only `columns` is used.
#' @param margin Share of the photo to leave empty along each edge, from 0 to
#'   0.45.
#' @param image_id Photos to use. Defaults to all photos without points.
#' @param seed Random seed.
#'
#' @return The project.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Place_Example"))
#' project <- add_photos(project, system.file("extdata", package = "pointcoral"))
#' project <- place_points(project, n = 2, layout = "stratified", rows = 3, columns = 4)
#' project
place_points <- function(project, n = 50, layout = c("random", "stratified", "grid", "square"),
                         rows = 5, columns = 5, margin = 0, image_id = NULL, seed = 1) {
  layout <- match.arg(layout)
  if (margin < 0 || margin > 0.45) cli::cli_abort("{.arg margin} must be between 0 and 0.45.")
  open <- setdiff(project$photos$image_id, project$points$image_id)
  if (is.null(image_id)) image_id <- open
  busy <- setdiff(image_id, open)
  if (length(busy) > 0L) {
    cli::cli_abort("{length(busy)} photo{?s} already {?has/have} points: {.val {utils::head(busy, 3)}}.")
  }
  if (length(image_id) == 0L) cli::cli_abort("Every photo already has points.")
  size <- project$photos[match(image_id, project$photos$image_id), ]
  if (anyNA(size$image_width)) cli::cli_abort("Some photos were not found, so their size is unknown.")

  new <- withr_seed(seed, dplyr::bind_rows(lapply(seq_along(image_id), function(i) {
    xy <- pc_layout_points(size$image_width[i], size$image_height[i], n, layout, rows, columns, margin)
    tibble::tibble(image_id = image_id[i], point_id = seq_len(nrow(xy)), x_px = xy$x, y_px = xy$y)
  })))
  new$source_format <- paste0("pointcoral ", layout)
  new$flagged <- new$moved <- FALSE
  project$points <- dplyr::bind_rows(project$points, pc_conform(new, pc_project_point_cols))
  project$settings[["point_layout"]] <- paste0(
    layout, ", n = ", n, ", rows = ", rows, ", columns = ", columns, ", margin = ", margin, ", seed = ", seed
  )
  save_project(project)
  project
}

pc_layout_points <- function(w, h, n, layout, rows, columns, margin) {
  x0 <- w * margin
  y0 <- h * margin
  bw <- w - 2 * x0
  bh <- h - 2 * y0
  if (layout == "random") {
    x <- x0 + stats::runif(n) * bw
    y <- y0 + stats::runif(n) * bh
  } else if (layout == "stratified") {
    cell <- expand.grid(k = seq_len(n), c = seq_len(columns), r = seq_len(rows))
    x <- x0 + (cell$c - 1 + stats::runif(nrow(cell))) * bw / columns
    y <- y0 + (cell$r - 1 + stats::runif(nrow(cell))) * bh / rows
  } else if (layout == "grid") {
    cell <- expand.grid(c = seq_len(columns), r = seq_len(rows))
    x <- x0 + (cell$c - 0.5) * bw / columns
    y <- y0 + (cell$r - 0.5) * bh / rows
  } else {
    step <- bw / columns
    rows <- max(1L, floor(bh / step))
    top <- y0 + (bh - rows * step) / 2
    cell <- expand.grid(c = seq_len(columns), r = seq_len(rows))
    x <- x0 + (cell$c - 0.5) * step
    y <- top + (cell$r - 0.5) * step
  }
  data.frame(
    x = pmin(as.integer(floor(x)), w - 1L),
    y = pmin(pmax(as.integer(floor(y)), 0L), h - 1L)
  )
}
