#' Find out which program wrote a point count file
#'
#' @param path Path to a file.
#'
#' @return One of `"cpce"`, `"cpce_workbook"`, `"coralnet"`, `"table"`, or
#'   `"unknown"`.
#' @export
#'
#' @examples
#' detect_point_format(system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral"))
detect_point_format <- function(path) {
  ext <- tolower(tools::file_ext(path))
  if (ext == "cpc") {
    return("cpce")
  }
  if (pc_is_raw_tab_workbook(path)) {
    return("cpce_workbook")
  }
  if (!ext %in% c("csv", "tsv", "txt", "xls", "xlsx")) {
    return("unknown")
  }
  cols <- tryCatch(names(pc_read_table(path, na = "")), error = function(e) character())
  if (all(c("name", "row", "column") %in% cols) && any(c("label", "label_code") %in% cols)) {
    return("coralnet")
  }
  if (length(cols) > 1L) "table" else "unknown"
}

#' Import points from any point count program
#'
#' Reads one or more files into the same table, whatever program made them.
#' CPCe files, CPCe Excel workbooks, and CoralNet files are recognized
#' automatically. For any other program, export a table with one row per point
#' and tell `columns` which column is which.
#'
#' @section Pixel numbering:
#' pointcoral counts pixels from 0. Some programs count from 1, including
#' CoralNet exports made before it changed its numbering. Set
#' `first_pixel = 1` for those files. The importer warns when positions only
#' make sense counted from 1.
#'
#' @param path A file, several files, or a folder.
#' @param columns Named character vector that matches your columns to
#'   pointcoral's: `photo`, `x`, `y`, `label`, and optionally `point`, `note`,
#'   and `expert`. For example `c(photo = "File", x = "PosX", y = "PosY",
#'   label = "Taxon")`. Leave it out to let pointcoral guess from common names.
#' @param photos Folder that holds the photos. Defaults to the folder of the
#'   files.
#' @param units `"pixel"` (default) or `"fraction"` when positions run from 0 to
#'   1 across the photo.
#' @param first_pixel `0` (default) or `1`.
#' @param format Skip detection by naming the format; see
#'   [detect_point_format()].
#'
#' @return A point table. Points from a CPCe Excel workbook have labels but no
#'   positions, because CPCe does not write positions there.
#' @export
#'
#' @examples
#' # A table from another program
#' f <- tempfile(fileext = ".csv")
#' write.csv(data.frame(
#'   File = "HIW_158_W_U-1.jpg", PosX = c(10, 400), PosY = c(20, 300),
#'   Taxon = c("Sponge", "Sand")
#' ), f, row.names = FALSE)
#' import_points(
#'   f,
#'   columns = c(photo = "File", x = "PosX", y = "PosY", label = "Taxon"),
#'   photos = system.file("extdata", package = "pointcoral")
#' )
import_points <- function(path,
                          columns = NULL,
                          photos = NULL,
                          units = c("pixel", "fraction"),
                          first_pixel = 0,
                          format = NULL) {
  units <- match.arg(units)
  if (!first_pixel %in% c(0, 1)) {
    cli::cli_abort("{.arg first_pixel} must be 0 or 1.")
  }
  missing <- path[!file.exists(path)]
  if (length(missing) > 0L) {
    cli::cli_abort("Not found: {.file {missing}}")
  }
  if (is.null(photos)) {
    photos <- if (dir.exists(path[1])) path[1] else dirname(path[1])
  }
  files <- pc_point_files(path)
  if (length(files) == 0L) {
    cli::cli_abort("No point count files found in {.file {path}}.")
  }

  problems <- character()
  out <- lapply(files, function(f) {
    tryCatch(
      {
        fmt <- if (is.null(format)) detect_point_format(f) else format
        x <- switch(fmt,
          cpce = read_cpce_file(f),
          cpce_workbook = pc_read_workbook_points(f),
          coralnet = pc_read_any_table(
            f,
            c(photo = "name", x = "column", y = "row", label = "label_code", label = "label"),
            units, first_pixel
          ),
          table = pc_read_any_table(f, columns, units, first_pixel),
          cli::cli_abort("{.file {basename(f)}} is not a point count file pointcoral can read.")
        )
        x$source_format <- fmt
        x$source_file <- pc_normalize_path(f)
        x
      },
      error = function(e) {
        problems <<- c(problems, stats::setNames(conditionMessage(e), f))
        NULL
      }
    )
  })
  out <- purrr::compact(out)
  if (length(out) == 0L) {
    cli::cli_abort(c("Nothing could be imported.", stats::setNames(utils::head(problems, 5), rep("x", min(5, length(problems))))))
  }
  if (length(problems) > 0L) {
    cli::cli_warn(c(
      "{length(problems)} file{?s} could not be read.",
      stats::setNames(paste0(basename(names(problems)), ": ", problems)[seq_len(min(5, length(problems)))], rep("x", min(5, length(problems))))
    ))
  }
  points <- dplyr::bind_rows(out)
  if (!"note" %in% names(points)) points$note <- NA_character_
  points$note <- dplyr::coalesce(points$note, points$notes)

  has_photos <- dir.exists(photos) && length(pc_list_photos(photos)) > 0L
  if (has_photos) {
    points <- match_images(points, photos)
  }
  points <- pc_finish_fractions(points)
  points <- pc_check_first_pixel(points, first_pixel)
  used <- unique(points$source_file)
  points <- pc_drop_repeats(points)
  attr(points, "files") <- used
  attr(points, "problems") <- problems
  points
}

# Point count files in a folder, or the files themselves.
pc_point_files <- function(path) {
  unlist(lapply(path, function(p) {
    if (!dir.exists(p)) {
      return(p)
    }
    f <- pc_list_input_files(p)
    keep <- tolower(tools::file_ext(f)) %in% c("cpc", "csv", "tsv", "txt", "xls", "xlsx") &
      !grepl("crosswalk|lookup|metadata|label_list|^~\\$", basename(f), ignore.case = TRUE) &
      !grepl(pc_output_file_pattern, basename(f), ignore.case = TRUE)
    f <- f[keep]
    cpc <- tolower(tools::file_ext(f)) == "cpc"
    # A folder of .cpc files usually also holds CPCe's own Excel summaries of
    # the same points, so only the .cpc files are read.
    if (any(cpc)) f[cpc] else f
  }))
}

pc_list_photos <- function(path, recursive = TRUE) {
  f <- list.files(path, recursive = recursive, full.names = TRUE)
  f[tolower(paste0(".", tools::file_ext(f))) %in% pc_image_extensions]
}

pc_read_workbook_points <- function(path) {
  raw <- read_cpce_output_raw_tabs(path, skip_deep_cres = FALSE)
  file <- if ("frame_image_name" %in% names(raw)) raw$frame_image_name else raw$image_name
  file <- basename(gsub("\\\\", "/", dplyr::coalesce(as.character(file), raw$image_name)))
  pc_complete_point_columns(tibble::tibble(
    image_file = file,
    image_id = tools::file_path_sans_ext(file),
    point_id = as.integer(raw$point_index),
    raw_code = raw$raw_data,
    raw_label = raw$raw_data,
    notes = if ("notes" %in% names(raw)) as.character(raw$notes) else NA_character_
  ))
}

pc_column_guesses <- list(
  photo = c("photo", "image", "image_name", "image_file", "filename", "file_name", "file", "name", "photo_name", "quadrat", "media", "point_media_key"),
  x = c("x_px", "x", "x_pixel", "pixel_x", "x_coord", "x_coordinate", "column", "col", "pos_x", "point_x"),
  y = c("y_px", "y", "y_pixel", "pixel_y", "y_coord", "y_coordinate", "row", "pos_y", "point_y"),
  label = c("label", "label_code", "label_name", "code", "raw_code", "raw_label", "class", "category", "taxon", "species", "annotation", "benthic_label", "id_name"),
  point = c("point", "point_id", "point_number", "point_no", "point_num"),
  note = c("note", "notes", "comment", "comments", "condition", "tag"),
  expert = c("expert", "annotator", "analyst", "reviewer", "user", "observer")
)

# Guess which columns hold what; also used by preview_points().
pc_guess_columns <- function(cols) {
  clean <- janitor::make_clean_names(cols)
  out <- lapply(pc_column_guesses, function(g) {
    hit <- match(g, clean)
    hit <- hit[!is.na(hit)]
    if (length(hit) > 0L) cols[hit[1]] else NA_character_
  })
  unlist(out)
}

pc_read_any_table <- function(path, columns, units, first_pixel) {
  dat <- pc_read_table(path, na = "")
  guessed <- pc_guess_columns(names(dat))
  if (!is.null(columns)) {
    ok <- names(columns) %in% names(pc_column_guesses)
    if (is.null(names(columns)) || !all(ok)) {
      cli::cli_abort("{.arg columns} can only name {.val {names(pc_column_guesses)}}.")
    }
    columns <- columns[!is.na(columns) & columns != ""]
    clean <- janitor::make_clean_names(columns, allow_dupes = TRUE)
    found <- clean %in% names(dat)
    # Two candidates may be given for one field; keep the first that exists.
    use <- stats::setNames(clean, names(columns))[found]
    use <- use[!duplicated(names(use))]
    lost <- setdiff(names(columns), names(use))
    if (length(lost) > 0L) {
      cli::cli_abort(c(
        "{.file {basename(path)}} has no column for {.field {lost}}.",
        "i" = "Its columns are {.val {names(dat)}}."
      ))
    }
    guessed[names(use)] <- use
  }
  need <- c("photo", "x", "y", "label")
  lost <- need[is.na(guessed[need])]
  if (length(lost) > 0L) {
    cli::cli_abort(c(
      "Which column holds the {.field {lost}} in {.file {basename(path)}}?",
      "i" = "Set {.arg columns}. The columns are {.val {names(dat)}}."
    ))
  }
  get <- function(f) if (is.na(guessed[[f]])) NULL else dat[[guessed[[f]]]]
  num <- function(f) suppressWarnings(as.numeric(get(f)))
  file <- basename(gsub("\\\\", "/", as.character(get("photo"))))
  id <- tools::file_path_sans_ext(file)
  x <- num("x")
  y <- num("y")
  point <- suppressWarnings(as.integer(get("point")))
  if (length(point) == 0L || anyNA(point) || anyDuplicated(paste(id, point))) {
    point <- as.integer(stats::ave(seq_along(id), id, FUN = seq_along))
  }
  text <- function(f) {
    v <- get(f)
    if (is.null(v)) NA_character_ else as.character(v)
  }
  out <- tibble::tibble(
    image_file = file, image_id = id, point_id = point,
    raw_code = text("label"), raw_label = text("label"),
    note = text("note"), reviewer = text("expert")
  )
  if (units == "fraction") {
    if (any(x < 0 | x > 1 | y < 0 | y > 1, na.rm = TRUE)) {
      cli::cli_abort("{.code units = \"fraction\"} needs positions between 0 and 1.")
    }
    out$fraction_x <- x
    out$fraction_y <- y
  } else {
    out$x_px <- as.integer(floor(x - first_pixel))
    out$y_px <- as.integer(floor(y - first_pixel))
  }
  for (col in intersect(c("site", "transect", "depth_m", "survey_date", "image_width", "image_height"), names(dat))) {
    out[[col]] <- dat[[col]]
  }
  if ("survey_date" %in% names(out)) {
    out$survey_date <- suppressWarnings(as.Date(as.character(out$survey_date), optional = TRUE))
  }
  for (col in intersect(c("site", "transect"), names(out))) out[[col]] <- as.character(out[[col]])
  if ("depth_m" %in% names(out)) out$depth_m <- suppressWarnings(as.numeric(out$depth_m))
  pc_complete_point_columns(out)
}

# Two files can hold the same points of one photo, for example when a file was
# saved again under the name of the next photo. Counting both would give that
# photo double weight. The first file is kept, and the one named after the photo
# comes first.
pc_drop_repeats <- function(points, source_col = "source_file") {
  src <- as.character(points[[source_col]])
  # Without a matched photo, only files in the same folder can share one.
  photo <- dplyr::coalesce(as.character(points$image_path), file.path(dirname(src), points$image_file))
  pair <- unique(data.frame(photo = photo, file = src))
  shared <- unique(pair$photo[duplicated(pair$photo)])
  if (length(shared) == 0L) {
    return(points)
  }
  drop <- rep(FALSE, nrow(points))
  copies <- clash <- character()
  for (ph in shared) {
    files <- pair$file[pair$photo == ph]
    stem <- function(x) tolower(tools::file_path_sans_ext(basename(x)))
    files <- files[order(stem(files) != stem(ph))]
    here <- which(photo == ph)
    spot <- ifelse(is.na(points$x_px[here]), paste("p", points$point_id[here]), paste(points$x_px[here], points$y_px[here]))
    for (k in seq_along(files)[-1]) {
      new <- src[here] == files[k]
      old <- src[here] %in% files[seq_len(k - 1L)] & !drop[here]
      hit <- match(spot[new], spot[old])
      if (all(is.na(hit))) next
      drop[here[new]] <- !is.na(hit)
      same <- identical(points$raw_label[here[new]][!is.na(hit)], points$raw_label[here[old]][hit[!is.na(hit)]])
      text <- paste0(basename(files[k]), " (photo ", basename(ph), ")")
      if (same) copies <- c(copies, text) else clash <- c(clash, text)
    }
  }
  if (length(copies) > 0L) {
    cli::cli_warn(c(
      "{length(copies)} file{?s} only repeat{?s/} the points of a photo that another file already covers. Those points were counted once.",
      stats::setNames(utils::head(copies, 10), rep("i", min(10, length(copies))))
    ))
  }
  if (length(clash) > 0L) {
    cli::cli_warn(c(
      "{length(clash)} file{?s} label{?s/} the same points of a photo differently from another file. The first file was kept.",
      stats::setNames(utils::head(clash, 10), rep("!", min(10, length(clash))))
    ))
  }
  points <- points[!drop, ]
  # Files that add different points to one photo may repeat the numbering.
  photo <- photo[!drop]
  for (ph in shared) {
    i <- which(photo == ph)
    if (anyDuplicated(points$point_id[i])) points$point_id[i] <- seq_along(i)
  }
  points
}

pc_finish_fractions <- function(points) {
  if (!"fraction_x" %in% names(points)) {
    return(points)
  }
  do <- !is.na(points$fraction_x) & !is.na(points$image_width)
  points$x_px[do] <- pc_pixel_index(points$fraction_x[do] * points$image_width[do], points$image_width[do])
  points$y_px[do] <- pc_pixel_index(points$fraction_y[do] * points$image_height[do], points$image_height[do])
  if (any(!is.na(points$fraction_x) & is.na(points$image_width))) {
    cli::cli_warn("Some positions could not be placed because their photo was not found.")
  }
  points$fraction_x <- points$fraction_y <- NULL
  points
}

pc_check_first_pixel <- function(points, first_pixel) {
  own <- is.na(points$cpce_x) & !is.na(points$x_px) & !is.na(points$image_width)
  if (first_pixel == 0 && any(own)) {
    p <- points[own, ]
    edge <- sum(p$x_px == p$image_width | p$y_px == p$image_height)
    beyond <- sum(p$x_px > p$image_width | p$y_px > p$image_height)
    if (edge > 0L && beyond == 0L && min(p$x_px, p$y_px) >= 1L) {
      cli::cli_warn(c(
        "These positions look like they count from 1, not 0.",
        "i" = "Import again with {.code first_pixel = 1}."
      ))
    }
  }
  points
}

#' Look at point files before importing them
#'
#' Says what kind of files were found. For a table, it also shows the first rows
#' and suggests which column holds the photo, position, and label.
#'
#' @param path A file, or a folder of files.
#'
#' @return A list with `path`, `format`, `columns` (column names), `guess`
#'   (the suggested columns), `preview` (the first rows), and `summary` (one
#'   sentence).
#' @seealso [add_points()] and [import_points()]
#' @export
#'
#' @examples
#' f <- tempfile(fileext = ".csv")
#' write.csv(data.frame(File = "a.jpg", X = 10, Y = 20, Taxon = "SPO"), f, row.names = FALSE)
#' look <- preview_points(f)
#' look$summary
#' look$guess
preview_points <- function(path) {
  if (!file.exists(path)) cli::cli_abort("Not found: {.file {path}}")
  files <- pc_point_files(path)
  if (length(files) == 0L) cli::cli_abort("No point count files found in {.file {path}}.")
  format <- detect_point_format(files[1])
  if (format == "unknown") cli::cli_abort("{.file {basename(files[1])}} is not a point count file pointcoral can read.")
  words <- c(cpce = "CPCe file", cpce_workbook = "CPCe Excel workbook", coralnet = "CoralNet file", table = "table")
  out <- list(
    path = path, format = format, columns = character(), guess = character(), preview = NULL,
    summary = paste0(
      length(files), " ", words[[format]], if (length(files) != 1L) "s", " found.",
      if (format == "cpce_workbook") " Workbooks have labels but no point positions." else ""
    )
  )
  if (format %in% c("table", "coralnet")) {
    x <- pc_read_table(files[1], na = "")
    out$columns <- names(x)
    out$guess <- pc_guess_columns(names(x))
    out$preview <- utils::head(x, 5)
  }
  out
}
