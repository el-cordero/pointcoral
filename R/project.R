pc_project_dirs <- c(
  photos = "1_photos", original = "2_original_data", points = "3_points",
  quality = "4_quality_check", composites = "5_composites",
  results = "6_results", exports = "7_exports"
)

pc_dir <- function(project, what, ...) {
  file.path(project$path, pc_project_dirs[[what]], ...)
}

pc_photo_cols <- c(
  image_id = "c", image_file = "c", image_path = "c", site = "c", transect = "c",
  depth_m = "d", survey_date = "D", image_width = "i", image_height = "i",
  px_per_cm = "d", reviewed = "l", comment = "c", original_path = "c"
)
pc_project_point_cols <- c(
  image_id = "c", point_id = "i", x_px = "i", y_px = "i", label = "c",
  raw_label = "c", note = "c", flagged = "l", moved = "l",
  x_px_orig = "i", y_px_orig = "i", cpce_x = "d", cpce_y = "d",
  expert = "c", source_format = "c", source_file = "c"
)
pc_history_cols <- c(
  edit_id = "i", time = "c", user = "c", action = "c", image_id = "c",
  point_id = "i", old_x = "i", old_y = "i", new_x = "i", new_y = "i",
  old_label = "c", new_label = "c", old_note = "c", new_note = "c",
  old_flag = "l", new_flag = "l", reason = "c", undone = "l"
)

pc_measure_cols <- c(
  measure_id = "i", image_id = "c", kind = "c", label = "c", name = "c", value = "d", unit = "c",
  px_per_cm = "d", size_px = "d", percent_of_photo = "d", x_px = "c", y_px = "c", time = "c"
)

pc_empty <- function(cols) {
  proto <- list(
    c = character(), i = integer(), d = numeric(), l = logical(),
    D = as.Date(character())
  )
  tibble::as_tibble(lapply(cols, function(x) proto[[x]]))
}

# Keep known columns with their types, add missing ones, keep extras at the end.
pc_conform <- function(data, cols) {
  data <- tibble::as_tibble(data)
  for (col in names(cols)) {
    v <- if (col %in% names(data)) data[[col]] else rep(NA, nrow(data))
    data[[col]] <- switch(cols[[col]],
      c = as.character(v),
      i = suppressWarnings(as.integer(v)),
      d = suppressWarnings(as.numeric(v)),
      l = as.logical(v),
      D = if (inherits(v, "Date")) v else suppressWarnings(as.Date(as.character(v), optional = TRUE))
    )
  }
  data[, c(names(cols), setdiff(names(data), names(cols)))]
}

# Missing values are written as empty cells so that a code spelled "NA" is safe.
# The file is written beside its target first, so an interrupted save never
# leaves a half-written table.
pc_save_csv <- function(data, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".saving")
  readr::write_csv(data, tmp, na = "")
  if (!file.rename(tmp, path)) {
    file.copy(tmp, path, overwrite = TRUE)
    unlink(tmp)
  }
  invisible(path)
}

pc_load_csv <- function(path, cols) {
  if (!file.exists(path)) {
    return(pc_empty(cols))
  }
  dat <- readr::read_csv(path, na = "", col_types = readr::cols(.default = "c"), progress = FALSE)
  pc_conform(dat, cols)
}

#' Create a project folder
#'
#' Makes one folder that holds everything for a study, with numbered folders in
#' the order you use them. Open `START_HERE.html` in that folder at any time to
#' see what is done and what comes next.
#'
#' Every change is saved as you make it. Original files are copied to
#' `2_original_data` and are never edited.
#'
#' | Folder | Contents |
#' |:--|:--|
#' | `1_photos` | Photo list, and the photos if you copy them |
#' | `2_original_data` | The files you imported, unchanged |
#' | `3_points` | Current points, label list, backups |
#' | `4_quality_check` | Overlays, photo checks, edit history |
#' | `5_composites` | Contact sheets and strips |
#' | `6_results` | Cover tables, charts, Excel workbook, report |
#' | `7_exports` | Files for CoralNet and model training |
#'
#' @param path Folder to create.
#' @param name Project name. Defaults to the folder name.
#'
#' @return A project, used by the other project functions and by the companion
#'   package pointcoralstudio.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "My_Reef"))
#' project
create_project <- function(path, name = basename(path)) {
  if (file.exists(file.path(path, "project_settings.csv"))) {
    cli::cli_abort(c(
      "There is already a project in {.file {path}}.",
      "i" = "Open it with {.fn open_project}."
    ))
  }
  if (dir.exists(path) && length(list.files(path)) > 0L) {
    cli::cli_abort(c(
      "{.file {path}} already has files in it.",
      "i" = "Choose a new folder name so your files stay separate from the project."
    ))
  }
  dir.create(path, recursive = TRUE, showWarnings = FALSE)
  path <- pc_normalize_path(path)
  for (d in pc_project_dirs) dir.create(file.path(path, d), showWarnings = FALSE)
  project <- structure(
    list(
      path = path,
      settings = c(
        name = name, created = format(Sys.time(), "%Y-%m-%d %H:%M"),
        pointcoral = as.character(utils::packageVersion("pointcoral"))
      ),
      photos = pc_empty(pc_photo_cols),
      points = pc_empty(pc_project_point_cols),
      labels = tibble::tibble(
        label = character(), name = character(), group = character(),
        color = character(), include = logical()
      ),
      history = pc_empty(pc_history_cols),
      measurements = pc_empty(pc_measure_cols)
    ),
    class = "pointcoral_project"
  )
  pc_mark_output_dir(path)
  pc_write_opener(path)
  save_project(project)
}

# Opens the project by clicking Source: with the mouse if pointcoralstudio is
# installed, and otherwise as `project`.
pc_write_opener <- function(path) {
  writeLines(c(
    "# Opens this project. In RStudio, open this file and click Source.",
    "folder <- dirname(",
    "  if (requireNamespace(\"rstudioapi\", quietly = TRUE) && rstudioapi::isAvailable()) {",
    "    rstudioapi::getSourceEditorContext()$path",
    "  } else {",
    "    file.path(getwd(), \"Open_project.R\")",
    "  }",
    ")",
    "",
    "if (requireNamespace(\"pointcoralstudio\", quietly = TRUE)) {",
    "  pointcoralstudio::open_studio(folder)",
    "} else {",
    "  library(pointcoral)",
    "  project <- open_project(folder)",
    "  print(project)",
    "}"
  ), file.path(path, "Open_project.R"))
}

#' Open or save a project
#'
#' @param path Project folder.
#' @param project A project from [create_project()] or `open_project()`.
#' @param parts What to save: any of `"settings"`, `"photos"`, `"points"`,
#'   `"labels"`, `"history"`, `"measurements"`, and `"start_page"`. Everything
#'   by default. The project functions save by themselves, so this is only needed
#'   after changing a table by hand.
#'
#' @return The project, invisibly for `save_project()`.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Open_Example"))
#' open_project(project$path)
open_project <- function(path) {
  f <- file.path(path, "project_settings.csv")
  if (!file.exists(f)) {
    cli::cli_abort(c(
      "{.file {path}} is not a pointcoral project.",
      "i" = "Choose the folder that contains {.file START_HERE.html}."
    ))
  }
  path <- pc_normalize_path(path)
  s <- readr::read_csv(f, na = "", col_types = "cc", progress = FALSE)
  project <- structure(list(path = path, settings = stats::setNames(s$value, s$setting)), class = "pointcoral_project")
  project$photos <- pc_load_csv(pc_dir(project, "photos", "photo_list.csv"), pc_photo_cols)
  project$photos$reviewed <- dplyr::coalesce(project$photos$reviewed, FALSE)
  project$photos$image_path <- pc_abs(project$photos$image_path, path)
  project$points <- pc_load_csv(pc_dir(project, "points", "points.csv"), pc_project_point_cols)
  project$points$flagged <- dplyr::coalesce(project$points$flagged, FALSE)
  project$points$moved <- dplyr::coalesce(project$points$moved, FALSE)
  project$labels <- pc_load_csv(
    pc_dir(project, "points", "label_list.csv"),
    c(label = "c", name = "c", group = "c", color = "c", include = "l")
  )
  project$history <- pc_load_csv(pc_dir(project, "quality", "edit_history.csv"), pc_history_cols)
  project$history$undone <- dplyr::coalesce(project$history$undone, FALSE)
  project$measurements <- pc_load_csv(pc_dir(project, "points", "measurements.csv"), pc_measure_cols)
  # Projects made while 0.3.0 was tested have an older version of this file.
  opener <- file.path(path, "Open_project.R")
  if (file.exists(opener) && any(grepl("pointcoral::pointcoral_app|Install the pointcoralstudio", readLines(opener, warn = FALSE)))) {
    try(pc_write_opener(path), silent = TRUE)
  }
  pc_remeasure(project)
}

pc_abs <- function(p, root) {
  rel <- !is.na(p) & !grepl("^(/|[A-Za-z]:|\\\\\\\\|~)", p)
  p[rel] <- file.path(root, p[rel])
  p
}

pc_rel <- function(p, root) {
  inside <- !is.na(p) & startsWith(p, paste0(root, "/"))
  p[inside] <- substring(p[inside], nchar(root) + 2L)
  p
}

#' @rdname open_project
#' @export
save_project <- function(project, parts = NULL) {
  all <- c("settings", "photos", "points", "labels", "history", "measurements", "start_page")
  parts <- if (is.null(parts)) all else rlang::arg_match(parts, all, multiple = TRUE)
  pc_save(project, parts)
  if ("start_page" %in% parts) pc_write_start_page(project)
  invisible(project)
}

pc_save <- function(project, what) {
  if ("settings" %in% what) {
    pc_save_csv(
      data.frame(setting = names(project$settings), value = unname(project$settings)),
      file.path(project$path, "project_settings.csv")
    )
  }
  if ("photos" %in% what) {
    x <- project$photos
    x$image_path <- pc_rel(x$image_path, project$path)
    pc_save_csv(x, pc_dir(project, "photos", "photo_list.csv"))
  }
  if ("points" %in% what) pc_save_csv(project$points, pc_dir(project, "points", "points.csv"))
  if ("labels" %in% what) pc_save_csv(project$labels, pc_dir(project, "points", "label_list.csv"))
  if ("history" %in% what) pc_save_csv(project$history, pc_dir(project, "quality", "edit_history.csv"))
  measured <- pc_dir(project, "points", "measurements.csv")
  # An empty table is written only to replace an older one.
  if ("measurements" %in% what && (nrow(project$measurements) > 0L || file.exists(measured))) {
    pc_save_csv(project$measurements, measured)
  }
  invisible(project)
}

#' Back up the points in a project, or restore a backup
#'
#' pointcoralstudio makes a backup each time it opens a project. The newest 20 are kept
#' in `3_points/backups`.
#'
#' @param project A project.
#' @param backup Name of a backup from `list_backups()`.
#'
#' @return `backup_project()` returns the backup name. `list_backups()` returns
#'   all names, newest first. `restore_backup()` returns the restored project,
#'   after backing up the current state so that it can be undone.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Backup_Example"))
#' backup_project(project)
#' list_backups(project)
backup_project <- function(project) {
  root <- pc_dir(project, "points", "backups")
  stamp <- format(Sys.time(), "%Y-%m-%d_%H%M%S")
  name <- stamp
  i <- 2L
  while (dir.exists(file.path(root, name))) {
    name <- paste0(stamp, "_", i)
    i <- i + 1L
  }
  dir.create(file.path(root, name), recursive = TRUE)
  pc_save_csv(project$points, file.path(root, name, "points.csv"))
  pc_save_csv(project$labels, file.path(root, name, "label_list.csv"))
  pc_save_csv(project$history, file.path(root, name, "edit_history.csv"))
  old <- list_backups(project)[-(1:20)]
  unlink(file.path(root, old), recursive = TRUE)
  invisible(name)
}

#' @rdname backup_project
#' @export
list_backups <- function(project) {
  sort(basename(list.dirs(pc_dir(project, "points", "backups"), recursive = FALSE)), decreasing = TRUE)
}

#' @rdname backup_project
#' @export
restore_backup <- function(project, backup) {
  if (!backup %in% list_backups(project)) {
    cli::cli_abort("There is no backup named {.val {backup}}.")
  }
  from <- pc_dir(project, "points", "backups", backup)
  points <- pc_load_csv(file.path(from, "points.csv"), pc_project_point_cols)
  labels <- pc_load_csv(
    file.path(from, "label_list.csv"),
    c(label = "c", name = "c", group = "c", color = "c", include = "l")
  )
  history <- pc_load_csv(file.path(from, "edit_history.csv"), pc_history_cols)
  backup_project(project)
  project$points <- points
  project$labels <- labels
  project$history <- history
  save_project(project)
  project
}

#' Add photos to a project
#'
#' By default photos stay where they are and the project remembers their
#' location. Set `copy = TRUE` to copy them into `1_photos`, which makes the
#' project self-contained but uses more disk space.
#'
#' Photos that share a file name keep separate entries, told apart by folder.
#'
#' @param project A project.
#' @param path Folder of photos, or the paths of individual photos.
#' @param copy Whether to copy the photos into the project.
#'
#' @return The project.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Photo_Example"))
#' project <- add_photos(project, system.file("extdata", package = "pointcoral"))
#' project$photos[c("image_id", "image_width", "image_height")]
add_photos <- function(project, path, copy = FALSE) {
  files <- unlist(lapply(path, function(p) if (dir.exists(p)) pc_list_photos(p) else p))
  files <- files[file.exists(files)]
  if (length(files) == 0L) {
    cli::cli_abort("No photos found in {.file {path}}.")
  }
  files <- pc_natural_sort(unique(pc_normalize_path(files)))
  project <- pc_register_photos(project, files, copy = copy)
  save_project(project)
  project
}

#' Link a project photo to its file
#'
#' Use this when a photo was renamed or moved after its points were imported.
#'
#' @param project A project.
#' @param image_id Photo in the project.
#' @param path The photo file.
#'
#' @return The project.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Link_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' photo <- system.file("extdata", "H_211_E_U-1.jpg", package = "pointcoral")
#' project <- link_photo(project, "H_211_E_U-1", photo)
link_photo <- function(project, image_id, path) {
  at <- match(image_id, project$photos$image_id)
  if (is.na(at)) cli::cli_abort("Not in this project: {.val {image_id}}.")
  if (!file.exists(path)) cli::cli_abort("Not found: {.file {path}}")
  path <- pc_normalize_path(path)
  size <- pc_image_size(path)
  old <- c(project$photos$image_width[at], project$photos$image_height[at])
  here <- project$points$image_id == image_id & !is.na(project$points$x_px)
  if (any(here) && !anyNA(old) && any(old != size)) {
    if (abs(old[1] / old[2] / (size[1] / size[2]) - 1) > 0.005) {
      cli::cli_abort(c(
        "{.file {basename(path)}} has a different shape from the photo the points were placed on.",
        "i" = "The points were placed on a photo of {old[1]} by {old[2]} pixels. This one is {size[1]} by {size[2]}."
      ))
    }
    # Same picture at another resolution, so move the points with it.
    for (col in c("x_px", "x_px_orig")) project$points[[col]][here] <- as.integer(floor((project$points[[col]][here] + 0.5) * size[1] / old[1]))
    for (col in c("y_px", "y_px_orig")) project$points[[col]][here] <- as.integer(floor((project$points[[col]][here] + 0.5) * size[2] / old[2]))
  }
  project$photos$image_path[at] <- project$photos$original_path[at] <- path
  project$photos$image_width[at] <- size[1]
  project$photos$image_height[at] <- size[2]
  save_project(project)
  project
}

pc_natural_sort <- function(x) {
  key <- vapply(x, function(s) {
    parts <- regmatches(s, gregexpr("[0-9]+|[^0-9]+", s))[[1]]
    num <- grepl("^[0-9]+$", parts)
    parts[num] <- formatC(as.numeric(parts[num]), width = 15, format = "f", digits = 0, flag = "0")
    paste(tolower(parts), collapse = "")
  }, character(1), USE.NAMES = FALSE)
  x[order(key)]
}

pc_register_photos <- function(project, files, copy = FALSE, meta = NULL) {
  known <- c(project$photos$image_path, project$photos$original_path)
  new <- files[!files %in% known]
  if (length(new) == 0L) {
    return(project)
  }
  stem <- tools::file_path_sans_ext(basename(new))
  taken <- project$photos$image_id
  dup <- stem %in% stem[duplicated(tolower(stem))] | tolower(stem) %in% tolower(taken)
  id <- ifelse(dup, paste0(stem, " (", basename(dirname(new)), ")"), stem)
  all_id <- make.unique(c(taken, id), sep = " ")
  id <- all_id[-seq_along(taken)]
  if (length(taken) == 0L) id <- all_id

  size <- lapply(new, function(f) tryCatch(pc_image_size(f), error = function(e) c(NA_integer_, NA_integer_)))
  original <- new
  if (isTRUE(copy)) {
    to <- pc_dir(project, "photos", paste0(pc_file_name(id), ".", tools::file_ext(new)))
    file.copy(new, to, overwrite = FALSE)
    new <- pc_normalize_path(to)
  }
  add <- tibble::tibble(
    image_id = id, image_file = basename(original), image_path = new,
    image_width = vapply(size, `[`, integer(1), 1),
    image_height = vapply(size, `[`, integer(1), 2),
    reviewed = FALSE, original_path = original
  )
  waiting <- project$photos$image_id[is.na(project$photos$image_path)]
  project$photos <- pc_conform(dplyr::bind_rows(project$photos, add), pc_photo_cols)
  # Link photos that points were imported for before the photos were found. When
  # a name is used in several folders, the folder must match too.
  for (k in seq_len(nrow(add))) {
    at <- match(waiting, project$photos$image_id)
    hit <- waiting[tolower(project$photos$image_file[at]) == tolower(add$image_file[k])]
    if (length(hit) > 1L) hit <- hit[endsWith(hit, paste0("(", basename(dirname(original[k])), ")"))]
    if (length(hit) != 1L) next
    i <- match(hit, project$photos$image_id)
    j <- match(add$image_id[k], project$photos$image_id)
    for (col in c("image_path", "image_width", "image_height", "original_path")) {
      project$photos[[col]][i] <- project$photos[[col]][j]
    }
    project$photos <- project$photos[-j, ]
    waiting <- setdiff(waiting, hit)
  }
  project
}

# A safe file name that still reads like the original.
pc_file_name <- function(x) {
  gsub("[^A-Za-z0-9 ._()-]+", "_", x)
}

#' Add points to a project
#'
#' Imports points from any program (see [import_points()]), copies the original
#' files into the project, and adds any photos found with them.
#'
#' Photos that already have points are skipped unless `replace = TRUE`, so
#' importing the same folder twice does no harm.
#'
#' @param project A project.
#' @param path Files or folder to import.
#' @param replace Whether to replace the points of photos that already have
#'   some. A backup is made first.
#' @inheritParams import_points
#' @param copy_photos Whether to copy photos into the project.
#'
#' @return The project.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Points_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' project
add_points <- function(project, path, columns = NULL, photos = NULL,
                       units = "pixel", first_pixel = 0, format = NULL,
                       replace = FALSE, copy_photos = FALSE) {
  points <- import_points(path, columns = columns, photos = photos, units = units, first_pixel = first_pixel, format = format)
  problems <- attr(points, "problems")
  used <- attr(points, "files")

  found <- unique(points$image_path[!is.na(points$image_path)])
  if (length(found) > 0L) {
    project <- pc_register_photos(project, found, copy = copy_photos)
  }
  id <- project$photos$image_id[match(points$image_path, project$photos$original_path)]
  by_path <- project$photos$image_id[match(points$image_path, project$photos$image_path)]
  by_name <- project$photos$image_id[match(tolower(points$image_file), tolower(project$photos$image_file))]
  id <- dplyr::coalesce(id, by_path, ifelse(is.na(points$image_path), by_name, NA_character_))
  lost <- is.na(id)
  if (any(lost)) {
    # Without the photos, a name used in two folders means two photos.
    dir <- dirname(points$source_file)
    key <- paste(points$image_file, dir, sep = "\r")
    first <- which(lost & !duplicated(ifelse(lost, key, NA)))
    need <- points[first, c("image_id", "image_file")]
    twice <- tolower(need$image_file) %in% tolower(need$image_file[duplicated(tolower(need$image_file))])
    need$image_id[twice] <- paste0(need$image_id[twice], " (", basename(dir[first][twice]), ")")
    need$image_id <- make.unique(c(project$photos$image_id, need$image_id), sep = " ")[length(project$photos$image_id) + seq_len(nrow(need))]
    need$reviewed <- FALSE
    project$photos <- pc_conform(dplyr::bind_rows(project$photos, need), pc_photo_cols)
    id[lost] <- need$image_id[match(key[lost], key[first])]
  }
  points$image_id <- id

  first <- points[!duplicated(points$image_id), ]
  at <- match(first$image_id, project$photos$image_id)
  for (col in intersect(c("site", "transect", "depth_m", "survey_date"), names(first))) {
    project$photos[[col]][at] <- dplyr::coalesce(project$photos[[col]][at], first[[col]])
  }

  old <- unique(points$image_id[points$image_id %in% project$points$image_id])
  if (length(old) > 0L) {
    if (isTRUE(replace)) {
      backup_project(project)
      project$points <- project$points[!project$points$image_id %in% old, ]
      project$history <- project$history[!project$history$image_id %in% old, ]
      cli::cli_inform("Replaced the points of {length(old)} photo{?s}.")
    } else {
      points <- points[!points$image_id %in% old, ]
      cli::cli_inform("Skipped {length(old)} photo{?s} that already {?has/have} points.")
    }
  }
  if (nrow(points) > 0L) {
    points$expert <- points$reviewer
    points$label <- points$raw_label
    kept <- pc_copy_originals(project, used)
    points$source_file <- kept[match(points$source_file, used)]
    points$flagged <- FALSE
    points$moved <- FALSE
    points <- pc_conform(points, pc_project_point_cols)[, names(pc_project_point_cols)]
    project$points <- dplyr::bind_rows(project$points[, names(pc_project_point_cols)], points)
    project$labels <- pc_add_missing_labels(project$labels, points$label)
  }
  save_project(project)
  if (length(path) == 1L && dir.exists(path)) {
    there <- pc_normalize_path(pc_list_photos(path))
    bare <- setdiff(there, c(project$photos$original_path, project$photos$image_path))
    if (length(bare) > 0L) {
      cli::cli_inform(c(
        "{length(bare)} photo{?s} in this folder {?has/have} no points: {.val {utils::head(basename(bare), 5)}}.",
        "i" = "Use {.fn add_photos} if you want to label {cli::qty(bare)}{?it/them}."
      ))
    }
  }
  attr(project, "problems") <- problems
  project
}

pc_copy_originals <- function(project, files) {
  root <- pc_dir(project, "original")
  u <- unique(files)
  common <- if (length(unique(dirname(u))) > 1L) {
    parts <- strsplit(dirname(u), "/", fixed = TRUE)
    n <- 0L
    while (n < min(lengths(parts)) && length(unique(vapply(parts, `[`, character(1), n + 1L))) == 1L) n <- n + 1L
    paste0(paste(parts[[1]][seq_len(n)], collapse = "/"), "/")
  } else {
    paste0(dirname(u[1]), "/")
  }
  rel <- substring(u, nchar(common) + 1L)
  to <- file.path(root, rel)
  for (d in unique(dirname(to))) dir.create(d, recursive = TRUE, showWarnings = FALSE)
  # Never overwrite an original; a different file with the same name gets a number.
  for (i in seq_along(to)) {
    if (file.exists(to[i]) && unname(tools::md5sum(to[i])) != unname(tools::md5sum(u[i]))) {
      to[i] <- pc_make_unique_file(to[i])
    }
    if (!file.exists(to[i])) file.copy(u[i], to[i])
  }
  pc_rel(pc_normalize_path(to), project$path)[match(files, u)]
}

pc_add_missing_labels <- function(labels, seen) {
  new <- setdiff(sort(unique(seen[!is.na(seen) & seen != ""])), labels$label)
  if (length(new) == 0L) {
    return(labels)
  }
  used <- nrow(labels)
  dplyr::bind_rows(labels, tibble::tibble(
    label = new, name = new, group = new,
    color = pc_palette(used + length(new))[used + seq_along(new)],
    include = !toupper(new) %in% c("TAPE", "WAND", "SHAD", "SHADOW")
  ))
}

#' Describe the photos in a project
#'
#' Adds site, transect, depth, date, or any other field to the photo list, from
#' a table or from a pattern in the photo names. See [add_image_metadata()] for
#' how `pattern` and `fields` work.
#'
#' @param project A project.
#' @param info Data frame, or path to a table, with an `image_id` or
#'   `image_file` column.
#' @param pattern,fields See [add_image_metadata()].
#'
#' @return The project.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Info_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' project <- set_photo_info(project, pattern = "^(.*)-[0-9]+$", fields = "transect")
#' project$photos[c("image_id", "site", "transect")]
set_photo_info <- function(project, info = NULL, pattern = NULL, fields = NULL) {
  by <- "image_id"
  if (!is.null(info)) {
    if (is.character(info)) info <- pc_read_table(info)
    if (!"image_id" %in% names(info)) by <- "image_file"
  }
  x <- project$photos
  keep <- names(x)
  out <- add_image_metadata(x, metadata = info, pattern = pattern, fields = fields, by = by)
  new <- setdiff(c(names(info), fields), c(keep, NA))
  project$photos <- pc_conform(out[, unique(c(keep, new))], pc_photo_cols)
  save_project(project)
  project
}

#' Set the label names and groups in a project
#'
#' `set_labels()` fills in names, groups, and colors from a label list.
#' `set_groups()` puts labels into categories you choose. Labels you leave out
#' of a group stay on their own. You can keep several groupings side by side by
#' giving each one a different `grouping` name.
#'
#' @param project A project.
#' @param labels A label list from [read_label_list()], or a path to one.
#' @param groups A named list or a data frame; see [group_labels()].
#' @param grouping Name of the grouping to change. `"group"` is the default one.
#' @param reset For `set_groups()`, whether to first separate every label.
#'
#' @return The project.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Group_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' project <- set_groups(project, list(Sediment = c("S", "P")), reset = TRUE)
#' project$labels
set_labels <- function(project, labels) {
  if (is.character(labels)) labels <- read_label_list(labels)
  pc_require_columns(labels, "label", "labels")
  x <- pc_add_missing_labels(project$labels, labels$label)
  at <- match(labels$label, x$label)
  for (col in intersect(c("name", "group", "include"), names(labels))) {
    x[[col]][at] <- dplyr::coalesce(labels[[col]], x[[col]][at])
  }
  project$labels <- x
  pc_save(project, "labels")
  project
}

#' @rdname set_labels
#' @export
set_groups <- function(project, groups, grouping = "group", reset = FALSE) {
  if (grouping %in% c("label", "name", "color", "include")) {
    cli::cli_abort("{.val {grouping}} is already used for something else. Choose another name.")
  }
  map <- pc_group_map(groups)
  unknown <- setdiff(map$label, project$labels$label)
  if (length(unknown) > 0L) {
    cli::cli_abort("Not in the label list: {.val {unknown}}.")
  }
  x <- project$labels
  if (reset || !grouping %in% names(x)) x[[grouping]] <- x$name
  x[[grouping]][match(map$label, x$label)] <- map$group
  project$labels <- x
  pc_save(project, "labels")
  project
}

#' Get the points of a project as a table
#'
#' Joins points with photo details, label names, and groups. The result works
#' with every other pointcoral function.
#'
#' @param project A project.
#' @param grouping Which grouping to use for `group`, `major_category`, and
#'   `ml_class`.
#'
#' @return A point table.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Table_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' head(project_points(project)[c("image_id", "point_id", "label", "group")])
project_points <- function(project, grouping = "group") {
  if (!grouping %in% names(project$labels)) {
    cli::cli_abort("There is no grouping named {.val {grouping}}.")
  }
  p <- project$points
  at <- match(p$image_id, project$photos$image_id)
  for (col in setdiff(names(project$photos), c("image_id", "reviewed", "comment", "original_path"))) {
    p[[col]] <- project$photos[[col]][at]
  }
  l <- match(p$label, project$labels$label)
  p$group <- project$labels[[grouping]][l]
  p$full_label <- p$clean_label <- project$labels$name[l]
  p$major_category <- p$ml_class <- p$group
  p$include_in_analysis <- project$labels$include[l]
  p$raw_code <- p$label
  p$notes <- p$note
  p$reviewer <- p$expert
  pc_complete_point_columns(p)
}

#' See how far along a project is
#'
#' `project_status()` counts photos, points, and edits. `project_steps()` lists
#' the steps from photos to results and which are done. `find_issues()` lists
#' what needs attention, such as points without a label, points outside the
#' photo, and photos that were not found.
#'
#' @param project A project.
#'
#' @return `project_status()` returns a one-row tibble. `project_steps()` and
#'   `find_issues()` return one row for each step or issue. Their `tab` and `go`
#'   columns are used by pointcoralstudio.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Status_Example"))
#' project_status(project)
#' project_steps(project)[c("step", "done")]
#' find_issues(project)
project_status <- function(project) {
  p <- project$points
  live <- project$history[!project$history$undone, ]
  tibble::tibble(
    photos = nrow(project$photos),
    photos_missing = sum(is.na(project$photos$image_path) | !file.exists(dplyr::coalesce(project$photos$image_path, ""))),
    photos_reviewed = sum(project$photos$reviewed),
    points = nrow(p),
    unlabeled = sum(is.na(p$label) | p$label == ""),
    flagged = sum(p$flagged),
    no_position = sum(is.na(p$x_px)),
    edits = length(unique(live$edit_id)),
    without_transect = sum(is.na(project$photos$transect))
  )
}

#' @export
print.pointcoral_project <- function(x, ...) {
  s <- project_status(x)
  cli::cli_text("{.strong {x$settings[['name']]}}")
  cli::cli_text("{.file {x$path}}")
  cli::cli_bullets(c(
    "*" = "{s$photos} photo{?s}, {s$photos_reviewed} reviewed",
    "*" = "{s$points} point{?s}, {s$unlabeled} without a label, {s$flagged} flagged",
    "*" = "{nrow(x$labels)} label{?s}, {s$edits} edit{?s}"
  ))
  invisible(x)
}

#' @rdname project_status
#' @export
find_issues <- function(project) {
  p <- project$points
  ph <- project$photos
  s <- project_status(project)
  out <- list()
  add <- function(text, detail, go = NA_character_) out[[length(out) + 1L]] <<- tibble::tibble(text = text, detail = detail, go = go)
  n <- function(x, one, many = paste0(one, "s")) paste(format(x, big.mark = ",", trim = TRUE), if (x == 1) one else many)
  some <- function(x) paste0(paste(utils::head(x, 4), collapse = ", "), if (length(x) > 4L) paste(" and", length(x) - 4L, "more"))
  if (s$unlabeled > 0) add("Points without a label", paste(n(s$unlabeled, "point"), "on", n(length(unique(p$image_id[is.na(p$label) | p$label == ""])), "photo")), "Points|open")
  if (s$flagged > 0) add("Flagged points", paste(n(s$flagged, "point"), "on", n(length(unique(p$image_id[p$flagged])), "photo")), "Points|flag")
  gone <- ph$image_id[is.na(ph$image_path) | !file.exists(dplyr::coalesce(ph$image_path, ""))]
  if (length(gone) > 0L) add("Photos not found", paste0(some(gone), ". Add their folder under Import."), "Import")
  bad <- ph$image_id[pc_is_damaged_photo(ph$image_path)]
  if (length(bad) > 0L) add("Damaged photo files", paste0(some(bad), ". These files are empty. Replace them with a copy from a backup."), paste0("Points|photo|", bad[1]))
  bare <- setdiff(ph$image_id, p$image_id)
  if (length(bare) > 0L) add("Photos without points", some(bare), paste0("Points|photo|", bare[1]))
  at <- match(p$image_id, ph$image_id)
  outside <- p$x_px < 0 | p$y_px < 0 | p$x_px >= ph$image_width[at] | p$y_px >= ph$image_height[at]
  if (any(outside, na.rm = TRUE)) {
    bad <- unique(p$image_id[which(outside)])
    add("Points outside the photo", paste0(n(sum(outside, na.rm = TRUE), "point"), ": ", some(bad)), paste0("Points|photo|", bad[1]))
  }
  if (nrow(p) > 0L) {
    count <- table(p$image_id)
    usual <- as.integer(names(sort(table(count), decreasing = TRUE))[1])
    odd <- names(count)[count != usual]
    if (length(odd) > 0L && length(odd) < length(count) / 2) {
      add("Different number of points", paste0("Most photos have ", usual, ". Not these: ", some(sprintf("%s (%d)", odd, count[odd]))), paste0("Points|photo|", odd[1]))
    }
    twice <- duplicated(p[c("image_id", "x_px", "y_px")]) & !is.na(p$x_px)
    if (any(twice)) {
      bad <- unique(p$image_id[twice])
      add("Two points in the same place", some(bad), paste0("Points|photo|", bad[1]))
    }
    blank <- project$labels$label[project$labels$label == project$labels$name & project$labels$label %in% p$label]
    if (length(blank) > 0L) add("Codes without a full name", some(blank), "Labels")
  }
  if (nrow(ph) > 0L && s$without_transect > 0) add("No transect entered", n(s$without_transect, "photo"), "Import")
  if (length(out) == 0L) tibble::tibble(text = character(), detail = character(), go = character()) else dplyr::bind_rows(out)
}

#' Get the path of a folder or file in a project
#'
#' @param project A project.
#' @param folder One of `"photos"`, `"original"`, `"points"`, `"quality"`,
#'   `"composites"`, `"results"`, and `"exports"`.
#' @param ... File name inside that folder.
#'
#' @return A path. The file does not need to exist.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Path_Example"))
#' project_path(project, "results", "Results.xlsx")
project_path <- function(project, folder, ...) {
  folder <- rlang::arg_match0(folder, names(pc_project_dirs))
  pc_dir(project, folder, ...)
}
