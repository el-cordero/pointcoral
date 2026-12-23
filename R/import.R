#' Convert CPCe coordinates to image pixel coordinates
#'
#' Converts point coordinates from the CPCe coordinate space to pixel indices
#' in the matched image by proportional scaling. Original CPCe coordinates are
#' preserved.
#'
#' @section Pixel convention:
#' `x_px` and `y_px` are **0-based pixel indices**: column 0 is the left edge,
#' row 0 is the top edge, and valid values run from 0 to `image_width - 1` and
#' 0 to `image_height - 1`. This is the convention used by CoralNet, `magick`
#' crop offsets, and most Python imaging libraries. A point is assigned to the
#' pixel that contains it (`floor()` of the scaled position); a point lying
#' exactly on the right or bottom border is assigned to the last pixel.
#'
#' @param points A data frame with `cpce_x` and `cpce_y` columns.
#' @param cpce_width,cpce_height CPCe coordinate-space width and height. If
#'   `NULL`, the function uses `points$cpce_width` and `points$cpce_height`.
#' @param image_width,image_height Image width and height in pixels. If `NULL`,
#'   the function uses `points$image_width` and `points$image_height`.
#'
#' @return A tibble with updated `x_px` and `y_px` columns.
#' @export
#'
#' @examples
#' pts <- tibble::tibble(cpce_x = c(0, 50, 100), cpce_y = c(0, 25, 50))
#' convert_cpce_coords(pts, 100, 50, 1000, 500)
convert_cpce_coords <- function(points,
                                cpce_width = NULL,
                                cpce_height = NULL,
                                image_width = NULL,
                                image_height = NULL) {
  points <- tibble::as_tibble(points)
  pc_require_columns(points, c("cpce_x", "cpce_y"), "points")

  n <- nrow(points)

  use_arg <- function(value, col) {
    if (is.null(value)) {
      pc_require_columns(points, col, "points")
      return(points[[col]])
    }
    if (length(value) == 1L) {
      return(rep(value, n))
    }
    if (length(value) != n) {
      cli::cli_abort("{.arg {col}} must have length 1 or the same length as {.arg points}.")
    }
    value
  }

  cpce_width <- as.numeric(use_arg(cpce_width, "cpce_width"))
  cpce_height <- as.numeric(use_arg(cpce_height, "cpce_height"))
  image_width <- as.numeric(use_arg(image_width, "image_width"))
  image_height <- as.numeric(use_arg(image_height, "image_height"))

  points$cpce_width <- cpce_width
  points$cpce_height <- cpce_height
  points$image_width <- as.integer(image_width)
  points$image_height <- as.integer(image_height)

  ok <- !is.na(points$cpce_x) &
    !is.na(points$cpce_y) &
    !is.na(cpce_width) &
    !is.na(cpce_height) &
    !is.na(image_width) &
    !is.na(image_height) &
    cpce_width > 0 &
    cpce_height > 0

  x_px <- rep(NA_integer_, n)
  y_px <- rep(NA_integer_, n)
  # CPCe's frame can be up to one screen pixel larger than the photo, so a
  # point on the border may land just past the last pixel. Pull those back.
  x_px[ok] <- pc_pixel_index(points$cpce_x[ok] / cpce_width[ok] * image_width[ok], image_width[ok], slack = 1 + image_width[ok] / 1000)
  y_px[ok] <- pc_pixel_index(points$cpce_y[ok] / cpce_height[ok] * image_height[ok], image_height[ok], slack = 1 + image_height[ok] / 1000)

  points$x_px <- x_px
  points$y_px <- y_px
  points
}

#' Read one CPCe `.cpc` file
#'
#' Reads the text `.cpc` format written by CPCe: a header row (code file,
#' image path, coordinate-space width and height, and two further values), four
#' annotation-area (ROI) vertices, the point count, point coordinate rows, and
#' point label rows. If an image with the same basename is present next to the
#' `.cpc` file, image dimensions are read and `x_px`/`y_px` are calculated.
#'
#' @section Coordinate space:
#' CPCe stores point positions in its own units (15 units per pixel of the
#' image that was annotated). The header width and height describe the whole
#' image in those units, so they are the correct reference for scaling to the
#' matched image, even if that image has since been resized. The ROI vertices
#' only describe the annotation border, which can be smaller than the image.
#' `scale_by = "roi"` reproduces the pointcoral 0.1.0 behaviour and should only
#' be used to replicate old outputs.
#'
#' @section Labels:
#' Label rows are matched to coordinate rows by position, as CPCe writes them,
#' so a non-numeric point name in the label row cannot break the join. The
#' point name written by CPCe is kept in `cpce_point_label`.
#'
#' @section Sampling structure:
#' `.cpc` files do not record transects. `transect` is left missing (it was set
#' to the image ID in pointcoral 0.1.0) and `site` and `depth_m` are filled only
#' when the stored image path contains a folder such as `.../<site>/48 meters/`.
#' Use [add_image_metadata()] to supply the real structure.
#'
#' @param path Path to a `.cpc` file.
#' @param scale_by `"header"` (default) scales by the CPCe header width and
#'   height; `"roi"` scales by the maximum ROI vertex.
#'
#' @return A tidy point table. `inside_roi` flags points inside the annotation
#'   border.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' pts <- read_cpce_file(cpc)
#' dplyr::glimpse(pts)
read_cpce_file <- function(path, scale_by = c("header", "roi")) {
  scale_by <- match.arg(scale_by)
  if (!file.exists(path)) {
    cli::cli_abort("CPCe file does not exist: {.file {path}}")
  }

  if (pc_is_blank_file(path)) {
    cli::cli_abort(c(
      "{.file {basename(path)}} is damaged and cannot be read.",
      "i" = "Restore it from a backup. If you have the CPCe Excel workbook for these photos, import that to get the labels back, without positions."
    ))
  }
  lines <- readLines(path, warn = FALSE)
  lines <- sub("\r$", "", lines)
  if (length(lines) < 7L) {
    cli::cli_abort("CPCe file is too short to parse: {.file {path}}")
  }

  header <- pc_parse_csv_line(lines[1])
  codefile_path <- pc_or(header[1], NA_character_)
  image_path_cpce <- pc_or(header[2], NA_character_)
  header_num <- suppressWarnings(as.numeric(header[3:6]))
  cpce_header_width <- header_num[1]
  cpce_header_height <- header_num[2]

  roi <- purrr::map_dfr(seq_len(4), function(i) {
    vals <- strsplit(lines[i + 1L], ",", fixed = TRUE)[[1]]
    tibble::tibble(
      roi_vertex = i,
      roi_x = suppressWarnings(as.numeric(vals[1])),
      roi_y = suppressWarnings(as.numeric(vals[2]))
    )
  })

  n_points <- suppressWarnings(as.integer(trimws(lines[6])))
  if (is.na(n_points) || n_points < 1L) {
    cli::cli_abort("Could not parse point count in {.file {path}}.")
  }

  expected_lines <- 6L + (2L * n_points)
  if (length(lines) < expected_lines) {
    cli::cli_abort(
      "CPCe file has {length(lines)} lines but expected at least {expected_lines}: {.file {path}}"
    )
  }

  point_lines <- lines[seq.int(7L, 6L + n_points)]
  coords <- strsplit(point_lines, ",", fixed = TRUE)
  points <- tibble::tibble(
    point_id = seq_len(n_points),
    cpce_x = suppressWarnings(as.numeric(vapply(coords, `[`, character(1), 1))),
    cpce_y = suppressWarnings(as.numeric(vapply(coords, `[`, character(1), 2)))
  )

  label_lines <- lines[seq.int(7L + n_points, 6L + (2L * n_points))]
  labels <- purrr::map_dfr(label_lines, function(line) {
    vals <- pc_parse_csv_line(line)
    # CPCe label rows: "<point name>","<code>","Notes","<note text>".
    tibble::tibble(
      cpce_point_label = pc_or(vals[1], NA_character_),
      raw_code = pc_or(vals[2], NA_character_),
      raw_label = pc_or(vals[2], NA_character_),
      cpce_note_type = pc_or(vals[3], NA_character_),
      notes = pc_or(vals[4], NA_character_)
    )
  })
  labels$raw_code[labels$raw_code %in% ""] <- NA_character_
  labels$raw_label[labels$raw_label %in% ""] <- NA_character_
  labels$notes[labels$notes %in% ""] <- NA_character_

  image_meta <- pc_extract_image_metadata_from_path(image_path_cpce)
  sibling_image <- pc_find_sibling_image(path)
  image_info <- pc_get_image_info(sibling_image)

  roi_x_max <- suppressWarnings(max(roi$roi_x, na.rm = TRUE))
  roi_y_max <- suppressWarnings(max(roi$roi_y, na.rm = TRUE))
  roi_x_min <- suppressWarnings(min(roi$roi_x, na.rm = TRUE))
  roi_y_min <- suppressWarnings(min(roi$roi_y, na.rm = TRUE))
  header_ok <- is.finite(cpce_header_width) && is.finite(cpce_header_height) &&
    cpce_header_width > 0 && cpce_header_height > 0

  if (identical(scale_by, "header") && header_ok) {
    cpce_width <- cpce_header_width
    cpce_height <- cpce_header_height
    used_scale <- "header"
  } else {
    if (identical(scale_by, "header")) {
      cli::cli_warn("CPCe header dimensions are missing in {.file {path}}; scaling by ROI extent instead.")
    }
    cpce_width <- roi_x_max
    cpce_height <- roi_y_max
    used_scale <- "roi"
  }

  out <- dplyr::bind_cols(points, labels)
  out$project_id <- NA_character_
  out$site <- image_meta$site[1]
  out$transect <- NA_character_
  out$depth_m <- image_meta$depth_m[1]
  out$survey_date <- as.Date(NA)
  out$image_id <- image_meta$image_id[1]
  out$image_file <- image_meta$image_file[1]
  out$image_path <- image_info$image_path[1]
  out$cpce_width <- cpce_width
  out$cpce_height <- cpce_height
  out$image_width <- image_info$image_width[1]
  out$image_height <- image_info$image_height[1]
  out$cpc_file <- pc_normalize_path(path, must_work = TRUE)
  out$codefile_path <- codefile_path
  out$cpce_image_path <- image_path_cpce
  out$cpce_header_width <- cpce_header_width
  out$cpce_header_height <- cpce_header_height
  out$cpce_header_field5 <- header_num[3]
  out$cpce_header_field6 <- header_num[4]
  out$cpce_scale_by <- used_scale
  out$roi_x_min <- roi_x_min
  out$roi_x_max <- roi_x_max
  out$roi_y_min <- roi_y_min
  out$roi_y_max <- roi_y_max
  out$inside_roi <- out$cpce_x >= roi_x_min & out$cpce_x <= roi_x_max &
    out$cpce_y >= roi_y_min & out$cpce_y <= roi_y_max

  if (!is.na(out$image_width[1]) && !is.na(out$image_height[1])) {
    out <- convert_cpce_coords(out)
  } else {
    out$x_px <- NA_integer_
    out$y_px <- NA_integer_
  }

  pc_complete_point_columns(out)
}

#' Add site, transect, and other image metadata
#'
#' CPCe files do not record sampling structure, so `pointcoral` cannot know
#' which images belong to the same transect or site. Use this function to add
#' that structure from a lookup table, from a regular expression applied to the
#' image ID, or from your own function. Transect- and site-level summaries and
#' leakage-aware splits depend on these columns being correct.
#'
#' Values supplied here replace values already in `points` for the same
#' columns (for example, a `site` guessed from an old CPCe image path). When
#' several sources are given they are applied in the order `pattern`, `fn`,
#' `metadata`, so a lookup table has the final say.
#'
#' @param points A pointcoral point table.
#' @param metadata Optional data frame, or path to a CSV/TSV/XLS/XLSX file,
#'   with one row per image. It must contain the `by` column plus any metadata
#'   columns (for example `site`, `transect`, `depth_m`, `survey_date`,
#'   `reviewer`).
#' @param pattern Optional regular expression with capture groups, applied to
#'   the `by` column.
#' @param fields Names for the capture groups in `pattern`. Use `NA` to skip a
#'   group.
#' @param fn Optional function that takes a character vector of `by` values and
#'   returns a data frame with one row per value.
#' @param by Column used to match metadata rows; `"image_id"` (default) or
#'   `"image_file"`.
#'
#' @return `points` with metadata columns added or replaced.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' pts <- read_cpce_file(cpc)
#'
#' # From the image name: "HIW_158_W_U-1" -> transect "HIW_158_W_U", frame "1"
#' pts <- add_image_metadata(
#'   pts,
#'   pattern = "^(.*)-([0-9]+)$",
#'   fields = c("transect", "frame")
#' )
#' unique(pts[c("image_id", "site", "transect", "frame")])
#'
#' # From a lookup table
#' meta <- data.frame(image_id = "HIW_158_W_U-1", site = "Hole in the Wall")
#' add_image_metadata(pts, metadata = meta)$site[1]
add_image_metadata <- function(points,
                               metadata = NULL,
                               pattern = NULL,
                               fields = NULL,
                               fn = NULL,
                               by = c("image_id", "image_file")) {
  by <- match.arg(by)
  points <- tibble::as_tibble(points)
  pc_require_columns(points, by, "points")

  if (is.null(metadata) && is.null(pattern) && is.null(fn)) {
    cli::cli_abort("Supply at least one of {.arg metadata}, {.arg pattern}, or {.arg fn}.")
  }

  keys <- unique(as.character(points[[by]]))
  keys <- keys[!is.na(keys)]

  replace_cols <- function(points, meta) {
    meta <- tibble::as_tibble(meta)
    meta[[by]] <- as.character(meta[[by]])
    dup <- unique(meta[[by]][duplicated(meta[[by]])])
    if (length(dup) > 0L) {
      cli::cli_abort("Metadata has more than one row for {length(dup)} value{?s} of {.field {by}}: {.val {utils::head(dup, 5)}}.")
    }
    new_cols <- setdiff(names(meta), by)
    idx <- match(as.character(points[[by]]), meta[[by]])
    for (col in new_cols) {
      vals <- meta[[col]][idx]
      if (col %in% names(points)) {
        if (inherits(points[[col]], "Date") && !inherits(vals, "Date")) {
          vals <- as.Date(vals)
        } else if (is.character(points[[col]])) {
          vals <- as.character(vals)
        } else if (is.numeric(points[[col]]) && !is.numeric(vals)) {
          vals <- suppressWarnings(as.numeric(vals))
        }
        points[[col]] <- dplyr::coalesce(vals, points[[col]])
      } else {
        points[[col]] <- vals
      }
    }
    points
  }

  if (!is.null(pattern)) {
    if (is.null(fields)) {
      cli::cli_abort("{.arg fields} must name the capture groups in {.arg pattern}.")
    }
    m <- stringr::str_match(keys, pattern)
    if (ncol(m) - 1L != length(fields)) {
      cli::cli_abort("{.arg pattern} has {ncol(m) - 1L} capture group{?s} but {.arg fields} has {length(fields)} name{?s}.")
    }
    no_match <- keys[is.na(m[, 1])]
    if (length(no_match) > 0L) {
      cli::cli_warn("{length(no_match)} value{?s} of {.field {by}} did not match {.arg pattern}: {.val {utils::head(no_match, 5)}}")
    }
    meta <- tibble::tibble(.key = keys)
    names(meta) <- by
    for (j in seq_along(fields)) {
      if (!is.na(fields[j]) && nzchar(fields[j])) {
        meta[[fields[j]]] <- m[, j + 1L]
      }
    }
    points <- replace_cols(points, meta)
  }

  if (!is.null(fn)) {
    meta <- tibble::as_tibble(fn(keys))
    if (nrow(meta) != length(keys)) {
      cli::cli_abort("{.arg fn} must return one row per {.field {by}} value.")
    }
    if (!by %in% names(meta)) meta[[by]] <- keys
    points <- replace_cols(points, meta)
  }

  if (!is.null(metadata)) {
    if (is.character(metadata) && length(metadata) == 1L) {
      metadata <- pc_read_table(metadata)
    }
    metadata <- tibble::as_tibble(metadata)
    pc_require_columns(metadata, by, "metadata")
    missing_keys <- setdiff(keys, as.character(metadata[[by]]))
    if (length(missing_keys) > 0L) {
      cli::cli_warn("{length(missing_keys)} image{?s} ha{?s/ve} no row in {.arg metadata}: {.val {utils::head(missing_keys, 5)}}")
    }
    points <- replace_cols(points, metadata)
  }

  pc_complete_point_columns(points)
}

pc_default_crosswalk <- function() {
  path <- system.file("extdata", "pointcoral_example_crosswalk.csv", package = "pointcoral")
  if (!nzchar(path)) {
    path <- file.path("inst", "extdata", "pointcoral_example_crosswalk.csv")
  }
  read_label_crosswalk(path)
}

pc_raw_tab_crosswalk <- function(crosswalk) {
  if (is.null(crosswalk)) {
    return(pc_default_crosswalk())
  }
  if (is.character(crosswalk) && length(crosswalk) == 1L) {
    return(read_label_crosswalk(crosswalk))
  }
  tibble::as_tibble(crosswalk)
}

pc_major_category_from_cpce_group <- function(x) {
  x <- toupper(trimws(as.character(x)))
  dplyr::case_when(
    x %in% c("C", "CORAL", "CORAL (C)") ~ "CORAL (C)",
    x %in% c("G", "GORGONIAN", "GORGONIANS", "GORGONIANS (G)") ~ "GORGONIANS (G)",
    x %in% c("S", "SPONGE", "SPONGES", "SPONGES (S)") ~ "SPONGES (S)",
    x %in% c("Z", "ZOANTHID", "ZOANTHIDS", "ZOANTHIDS (Z)") ~ "ZOANTHIDS (Z)",
    x %in% c("MA", "MACROALGAE", "MACROALGAE (MA)") ~ "MACROALGAE (MA)",
    x %in% c("CA", "CORALLINE ALGAE", "CORALLINE ALGAE (CA)") ~ "CORALLINE ALGAE (CA)",
    x %in% c("SPR", "SAND, PAVEMENT, RUBBLE", "SAND, PAVEMENT, RUBBLE (SPR)") ~ "SAND, PAVEMENT, RUBBLE (SPR)",
    x %in% c("DCA", "DEAD CORAL WITH ALGAE", "DEAD CORAL WITH ALGAE (DCA)") ~ "DEAD CORAL WITH ALGAE (DCA)",
    x %in% c("DC", "DISEASED CORAL", "DISEASED CORALS", "DISEASED CORALS (DC)") ~ "DISEASED CORALS (DC)",
    x %in% c("TWS", "TAPE, WAND, SHADOW", "TAPE, WAND, SHADOW (TWS)") ~ "TAPE, WAND, SHADOW (TWS)",
    x %in% c("U", "UNKNOWN", "UNKNOWNS", "UNKNOWNS (U)") ~ "UNKNOWNS (U)",
    x %in% c("OL", "OTHER LIVE", "OTHER LIVE (OL)") ~ "OTHER LIVE (OL)",
    x %in% c("ASC", "ASCIDIAN") ~ "ASCIDIAN",
    x %in% c("PEYSSONNELIACEAE") ~ "PEYSSONNELIACEAE",
    x %in% c("CALCAREOUS GREEN") ~ "CALCAREOUS GREEN",
    is.na(x) | x == "" ~ NA_character_,
    TRUE ~ "UNASSIGNED"
  )
}

pc_is_raw_tab_workbook <- function(path) {
  ext <- tolower(tools::file_ext(path))
  if (!ext %in% c("xls", "xlsx")) {
    return(FALSE)
  }

  tryCatch(
    any(stringr::str_detect(readxl::excel_sheets(path), stringr::regex("_raw$", ignore_case = TRUE))),
    error = function(e) FALSE
  )
}

#' Read `_raw` sheets from a CPCe output workbook
#'
#' CPCe output workbooks often contain one worksheet per image, with raw point
#' annotation worksheets named like `image_name_raw`. This function reads only
#' those raw worksheets, skips `deep_cres_..._raw` worksheets by default, keeps
#' the raw worksheet columns, adds `image_name` and `point_index` as the first
#' columns, and adds a full `major_category` column using a label crosswalk.
#' `point_index` is a 1-based row index within each raw worksheet, matching the
#' CPCe point order.
#'
#' @param path Path to a CPCe output `.xls` or `.xlsx` workbook.
#' @param crosswalk Optional label crosswalk data frame or path. When `NULL`,
#'   the bundled example crosswalk is used. The raw CPCe label in the workbook
#'   is joined to `raw_code` or `raw_label`.
#' @param skip_deep_cres Whether to skip worksheets whose names start with
#'   `deep_cres_`. Those sheets use a different layout.
#' @param sheet_pattern Regular expression used to identify raw worksheets.
#'   Defaults to sheets ending in `_raw`.
#'
#' @return A tibble combining all selected raw worksheets. The first columns are
#'   `image_name` and `point_index`. The original CPCe raw major/group column is
#'   preserved as `cpce_major_category` when present.
#' @export
#'
#' @examples
#' xlsx <- system.file(
#'   "extdata", "pointcoral_example_cpce_output_raw_tabs.xlsx",
#'   package = "pointcoral"
#' )
#' read_cpce_output_raw_tabs(xlsx)
read_cpce_output_raw_tabs <- function(path,
                                      crosswalk = NULL,
                                      skip_deep_cres = TRUE,
                                      sheet_pattern = "_raw$") {
  if (!file.exists(path)) {
    cli::cli_abort("CPCe output workbook does not exist: {.file {path}}")
  }

  ext <- tolower(tools::file_ext(path))
  if (!ext %in% c("xls", "xlsx")) {
    cli::cli_abort("CPCe output workbook must be an {.file .xls} or {.file .xlsx} file.")
  }

  sheets <- readxl::excel_sheets(path)
  raw_sheets <- sheets[stringr::str_detect(tolower(sheets), stringr::regex(sheet_pattern, ignore_case = TRUE))]

  if (isTRUE(skip_deep_cres)) {
    raw_sheets <- raw_sheets[!stringr::str_detect(tolower(raw_sheets), "^deep_cres_")]
  }

  if (length(raw_sheets) == 0L) {
    cli::cli_abort(c(
      "No CPCe raw worksheets found in {.file {path}}.",
      "i" = "Expected sheet names ending in {.val _raw}.",
      "i" = "Sheets beginning with {.val deep_cres_} are skipped by default."
    ))
  }

  xwalk <- pc_raw_tab_crosswalk(crosswalk)
  join_col <- if ("raw_code" %in% names(xwalk)) "raw_code" else if ("raw_label" %in% names(xwalk)) "raw_label" else NA_character_
  if (is.na(join_col) || !"major_category" %in% names(xwalk)) {
    cli::cli_abort("Crosswalk must contain {.field raw_code} or {.field raw_label}, plus {.field major_category}.")
  }

  xwalk <- xwalk |>
    dplyr::transmute(
      raw_data = as.character(.data[[join_col]]),
      major_category = as.character(.data$major_category)
    ) |>
    dplyr::filter(!is.na(.data$raw_data), .data$raw_data != "") |>
    dplyr::distinct(.data$raw_data, .keep_all = TRUE)

  purrr::map_dfr(raw_sheets, function(sheet) {
    dat <- readxl::read_excel(path, sheet = sheet, col_names = TRUE, .name_repair = "minimal", na = "")
    blank_names <- is.na(names(dat)) | names(dat) == ""
    names(dat)[blank_names] <- paste0("column_", which(blank_names))
    dat <- janitor::clean_names(tibble::as_tibble(dat, .name_repair = "minimal"))

    if ("major_category" %in% names(dat)) {
      names(dat)[names(dat) == "major_category"] <- "cpce_major_category"
    }
    if ("group" %in% names(dat) && !"cpce_major_category" %in% names(dat)) {
      names(dat)[names(dat) == "group"] <- "cpce_major_category"
    }

    if (!"raw_data" %in% names(dat)) {
      cli::cli_abort(c(
        "Raw worksheet {.val {sheet}} does not contain a {.field Raw Data} column.",
        "i" = "Workbook: {.file {path}}"
      ))
    }

    dat <- dat |>
      dplyr::filter(!dplyr::if_all(dplyr::everything(), ~ is.na(.x))) |>
      dplyr::mutate(raw_data = as.character(.data$raw_data)) |>
      dplyr::filter(!is.na(.data$raw_data), .data$raw_data != "") |>
      dplyr::mutate(point_index = dplyr::row_number())

    dat <- dat |>
      dplyr::left_join(xwalk, by = "raw_data") |>
      dplyr::mutate(
        major_category = dplyr::coalesce(
          .data$major_category,
          if ("cpce_major_category" %in% names(dat)) {
            pc_major_category_from_cpce_group(.data$cpce_major_category)
          } else {
            NA_character_
          }
        ),
        image_name = stringr::str_remove(sheet, stringr::regex("_raw$", ignore_case = TRUE))
      )

    dat |>
      dplyr::select(
        dplyr::all_of("image_name"),
        dplyr::all_of("point_index"),
        dplyr::everything()
      )
  })
}

#' Read a CPCe CSV or Excel export
#'
#' Reads generic CPCe-like point exports from CSV, TSV, XLS, or XLSX files,
#' cleans column names, and maps common coordinate/label columns to the
#' pointcoral tidy point schema. Project-specific ecological "Data Summary"
#' workbooks are not fully translated yet because representative workbook
#' fixtures are not bundled with the package.
#'
#' Pixel columns found in the file (`x_px`, `y_px`, or synonyms such as
#' CoralNet's `Column` and `Row`) are assumed to already use pointcoral's
#' 0-based convention; see [convert_cpce_coords()].
#'
#' @param path Path to a CSV, TSV, XLS, or XLSX export.
#'
#' @return A tidy point table when point-like columns are present.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' pts <- read_cpce_file(cpc)
#' tmp <- tempfile(fileext = ".csv")
#' readr::write_csv(pts[, c("image_file", "point_id", "x_px", "y_px", "raw_label")], tmp)
#' read_cpce_export(tmp)
read_cpce_export <- function(path) {
  dat <- pc_read_table(path, na = "")

  copy_first <- function(df, target, candidates) {
    if (target %in% names(df)) {
      return(df)
    }
    hit <- intersect(candidates, names(df))
    if (length(hit) > 0) {
      df[[target]] <- df[[hit[1]]]
    }
    df
  }

  dat <- dat |>
    copy_first("point_id", c("point", "point_number", "point_no", "id")) |>
    copy_first("image_file", c("image", "photo", "filename", "file", "image_name", "name")) |>
    copy_first("image_path", c("path", "photo_path", "image_full_path")) |>
    copy_first("cpce_x", c("x_cpce", "x", "x_coord", "x_coordinate")) |>
    copy_first("cpce_y", c("y_cpce", "y", "y_coord", "y_coordinate")) |>
    copy_first("x_px", c("x_pixel", "x_img", "pixel_x", "column")) |>
    copy_first("y_px", c("y_pixel", "y_img", "pixel_y", "row")) |>
    copy_first("raw_code", c("code", "cpce_code", "label_code")) |>
    copy_first("raw_label", c("label", "class", "category", "benthic_label", "label_original")) |>
    copy_first("site", c("location", "site_name")) |>
    copy_first("transect", c("transect_name", "transect_id")) |>
    copy_first("survey_date", c("date", "sample_date"))

  if (!"raw_label" %in% names(dat) && "raw_code" %in% names(dat)) {
    dat$raw_label <- dat$raw_code
  }
  if (!"raw_code" %in% names(dat) && "raw_label" %in% names(dat)) {
    dat$raw_code <- dat$raw_label
  }

  has_label <- any(c("raw_code", "raw_label") %in% names(dat))
  has_coord <- all(c("cpce_x", "cpce_y") %in% names(dat)) ||
    all(c("x_px", "y_px") %in% names(dat))

  if (!has_label || !has_coord) {
    cli::cli_abort(c(
      "Could not identify point-like CPCe export columns in {.file {path}}.",
      "i" = "Need at least a raw label/code column and coordinate columns."
    ))
  }

  if (!"point_id" %in% names(dat)) {
    dat$point_id <- seq_len(nrow(dat))
  }
  if (!"image_file" %in% names(dat) && "image_path" %in% names(dat)) {
    dat$image_file <- basename(dat$image_path)
  }
  if (!"image_id" %in% names(dat) && "image_file" %in% names(dat)) {
    dat$image_id <- tools::file_path_sans_ext(basename(as.character(dat$image_file)))
  }

  numeric_cols <- intersect(
    c(
      "point_id", "cpce_x", "cpce_y", "x_px", "y_px", "cpce_width",
      "cpce_height", "image_width", "image_height", "class_id"
    ),
    names(dat)
  )
  dat[numeric_cols] <- lapply(dat[numeric_cols], function(x) suppressWarnings(as.numeric(x)))
  for (col in intersect(c("point_id", "class_id", "x_px", "y_px", "image_width", "image_height"), names(dat))) {
    dat[[col]] <- as.integer(dat[[col]])
  }
  for (col in intersect(c("raw_code", "raw_label", "image_file", "image_id"), names(dat))) {
    dat[[col]] <- as.character(dat[[col]])
  }

  if (pc_has_columns(dat, c("cpce_x", "cpce_y", "cpce_width", "cpce_height", "image_width", "image_height")) &&
    !pc_has_columns(dat, c("x_px", "y_px"))) {
    dat <- convert_cpce_coords(dat)
  }

  dat$source_file <- pc_normalize_path(path, must_work = TRUE)
  pc_complete_point_columns(dat)
}

#' Read CPCe files and exports from a folder
#'
#' Recursively reads supported CPCe-related files from a folder. `.cpc` files
#' are parsed with [read_cpce_file()]. CSV/TSV/XLS/XLSX files are attempted with
#' [read_cpce_export()].
#'
#' Files written by pointcoral itself are never imported: folders containing
#' the `.pointcoral_output` marker written by [write_pointcoral_dataset()] are
#' skipped, as are files with pointcoral output names (for example
#' `points_clean.csv` or `labels_train.csv`) and crosswalk, lookup, or metadata
#' tables.
#'
#' @param path Folder containing CPCe files/exports.
#' @param image_root Optional image root used to match image paths after import.
#' @param recursive Whether to search recursively.
#' @param exclude Optional regular expression; files whose path matches it are
#'   skipped.
#' @param scale_by Passed to [read_cpce_file()].
#'
#' @return A combined tidy point table.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' read_cpce_folder(example_dir, image_root = example_dir, recursive = FALSE)
read_cpce_folder <- function(path,
                             image_root = NULL,
                             recursive = TRUE,
                             exclude = NULL,
                             scale_by = c("header", "roi")) {
  scale_by <- match.arg(scale_by)
  if (!dir.exists(path)) {
    cli::cli_abort("CPCe folder does not exist: {.file {path}}")
  }

  files <- pc_list_input_files(path, recursive = recursive)
  supported <- files[tolower(tools::file_ext(files)) %in% c("cpc", "csv", "tsv", "txt", "xls", "xlsx")]
  supported <- supported[!grepl("crosswalk|class_lookup|lookup|metadata", basename(supported), ignore.case = TRUE)]
  # Field notes and code lists are not point files.
  supported <- supported[!(tolower(tools::file_ext(supported)) == "txt" &
    !vapply(supported, pc_looks_like_table, logical(1)))]
  supported <- supported[!grepl(pc_output_file_pattern, basename(supported), ignore.case = TRUE)]
  if (!is.null(exclude)) {
    supported <- supported[!grepl(exclude, supported)]
  }
  raw_tab_workbook <- vapply(supported, pc_is_raw_tab_workbook, logical(1))
  supported <- supported[!raw_tab_workbook]

  if (length(supported) == 0L) {
    cli::cli_abort(c(
      "No supported CPCe point files found in {.file {path}}.",
      "i" = "Use read_cpce_output_raw_tabs() for CPCe output workbooks with sheets ending in {.val _raw}."
    ))
  }

  out <- purrr::map(supported, function(file) {
    tryCatch(
      {
        ext <- tolower(tools::file_ext(file))
        if (identical(ext, "cpc")) {
          read_cpce_file(file, scale_by = scale_by)
        } else {
          read_cpce_export(file)
        }
      },
      error = function(e) {
        cli::cli_warn("Skipping {.file {file}}: {conditionMessage(e)}")
        NULL
      }
    )
  })

  out <- purrr::compact(out)
  if (length(out) == 0L) {
    cli::cli_abort("No CPCe files could be read successfully from {.file {path}}.")
  }

  points <- dplyr::bind_rows(out)
  if (!is.null(image_root)) {
    points <- match_images(points, image_root = image_root)
  }
  for (col in c("image_path", "source_file", "cpc_file")) {
    if (!col %in% names(points)) points[[col]] <- NA_character_
  }
  points$.source <- dplyr::coalesce(points$cpc_file, points$source_file)
  if (!anyNA(points$.source)) points <- pc_drop_repeats(points, ".source")
  points$.source <- NULL
  points
}

# List files under `path`, skipping folders that pointcoral wrote.
pc_list_input_files <- function(path, recursive = TRUE) {
  if (file.exists(file.path(path, pc_output_marker))) {
    return(character())
  }
  entries <- fs::dir_ls(path, recurse = FALSE, all = FALSE)
  is_dir <- fs::is_dir(entries)
  files <- as.character(entries[!is_dir])
  if (isTRUE(recursive)) {
    for (d in as.character(entries[is_dir])) {
      files <- c(files, pc_list_input_files(d, recursive = TRUE))
    }
  }
  files
}

# Photos are often renamed after they are labeled. A CPCe file records the frame
# size of its photo, so a renamed photo can still be recognized when it lies in
# the same folder, has exactly that size, and is the only one that does. This is
# common with photos cropped by hand, and never happens with photos straight
# from a camera, which all share one size.
pc_match_renamed <- function(points, image_files) {
  path <- points$image_path_new
  src <- rep(NA_character_, nrow(points))
  for (col in intersect(c("cpc_file", "source_file"), names(points))) {
    src <- dplyr::coalesce(src, as.character(points[[col]]))
  }
  open <- is.na(path) & !is.na(src)
  if (!any(open) || !pc_has_columns(points, c("cpce_width", "cpce_height"))) {
    return(path)
  }
  image_files <- pc_normalize_path(image_files)
  src <- pc_normalize_path(src)
  done <- character()
  for (dir in unique(dirname(src[open]))) {
    files <- unique(src[open & dirname(src) == dir])
    free <- setdiff(image_files[dirname(image_files) == dir], path)
    if (length(free) == 0L) next
    size <- lapply(free, function(f) tryCatch(pc_image_size(f), error = function(e) c(NA_integer_, NA_integer_)))
    w <- vapply(size, `[`, integer(1), 1)
    h <- vapply(size, `[`, integer(1), 2)
    row <- match(files, src)
    fits <- outer(seq_along(files), seq_along(free), Vectorize(function(i, j) {
      kx <- points$cpce_width[row[i]] / w[j]
      ky <- points$cpce_height[row[i]] / h[j]
      # Windows counts 15 units per pixel, or 12 on some screens.
      isTRUE(kx == ky && kx %in% c(15, 12))
    }))
    fits <- matrix(fits, length(files), length(free))
    sure <- which(fits & rowSums(fits) == 1L & rep(colSums(fits) == 1L, each = length(files)), arr.ind = TRUE)
    for (k in seq_len(nrow(sure))) {
      hit <- open & src == files[sure[k, 1]]
      path[hit] <- free[sure[k, 2]]
      done <- c(done, paste(points$image_file_match[which(hit)[1]], "is", basename(free[sure[k, 2]])))
    }
  }
  if (length(done) > 0L) {
    cli::cli_inform(c(
      "Recognized {length(done)} renamed photo{?s} by {cli::qty(done)}{?its/their} exact size.",
      stats::setNames(utils::head(done, 5), rep("i", min(5, length(done))))
    ))
  }
  path
}

# Choose one photo path per point row; see match_images().
pc_pick_images <- function(points, image_files, image_root) {
  src <- rep(NA_character_, nrow(points))
  for (col in intersect(c("cpc_file", "source_file"), names(points))) {
    src <- dplyr::coalesce(src, as.character(points[[col]]))
  }
  ratio <- if (pc_has_columns(points, c("cpce_width", "cpce_height"))) {
    as.numeric(points$cpce_width) / as.numeric(points$cpce_height)
  } else {
    rep(NA_real_, nrow(points))
  }
  key <- paste(points$image_file_match, src, ratio, sep = "\r")
  first <- which(!duplicated(key))
  by_name <- split(image_files, tolower(basename(image_files)))
  ambiguous <- character()

  pick <- vapply(first, function(i) {
    name <- points$image_file_match[i]
    hits <- by_name[[tolower(name)]]
    if (is.na(name) || length(hits) == 0L) {
      return(NA_character_)
    }
    if (length(hits) == 1L) {
      return(hits)
    }
    if (!is.na(src[i])) {
      beside <- hits[dirname(hits) == dirname(pc_normalize_path(src[i]))]
      if (length(beside) >= 1L) {
        return(beside[1])
      }
    }
    if (is.finite(ratio[i])) {
      size <- lapply(hits, pc_image_size)
      off <- vapply(size, function(z) abs(z[1] / z[2] / ratio[i] - 1), numeric(1))
      fits <- hits[which(off < 0.005)]
      if (length(fits) == 1L) {
        return(fits)
      }
    }
    ambiguous <<- c(ambiguous, name)
    hits[1]
  }, character(1))

  if (length(ambiguous) > 0L) {
    ambiguous <- unique(ambiguous)
    cli::cli_warn(c(
      "{length(ambiguous)} photo name{?s} appear{?s/} in more than one folder under {.file {image_root}}, so the first one was used.",
      "i" = "Check: {.field {utils::head(ambiguous, 5)}}"
    ))
  }
  pick[match(key, key[first])]
}

#' Match CPCe point rows to image files
#'
#' Matches `image_file` values in a point table to files under `image_root`.
#' Projects often hold several photos with the same file name, such as cropped
#' and uncropped copies. When a name is repeated, the photo in the same folder
#' as the source point file is used. If there is none, the photo whose shape
#' matches the annotated image is used. A warning lists names that are still
#' ambiguous. Matching ignores upper and lower case.
#'
#' Image dimensions are filled in, and pixel coordinates are recalculated from
#' the CPCe coordinates whenever CPCe and image dimensions are available.
#'
#' @param points A pointcoral point table.
#' @param image_root Root folder containing images.
#' @param image_col Column in `points` containing image file names.
#'
#' @return A point table with `image_path`, `image_width`, and `image_height`.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
#' pts$image_path <- NA_character_
#' match_images(pts, image_root = example_dir)
match_images <- function(points, image_root, image_col = "image_file") {
  points <- tibble::as_tibble(points)
  if (!dir.exists(image_root)) {
    cli::cli_abort("Image root does not exist: {.file {image_root}}")
  }

  if (!image_col %in% names(points)) {
    cli::cli_abort("{.arg points} does not contain image column {.field {image_col}}.")
  }

  image_files <- fs::dir_ls(image_root, recurse = TRUE, type = "file")
  image_files <- image_files[tolower(paste0(".", tools::file_ext(image_files))) %in% tolower(pc_image_extensions)]

  if (length(image_files) == 0L) {
    cli::cli_abort("No image files found under {.file {image_root}}.")
  }

  points$image_file_match <- basename(gsub("\\\\", "/", as.character(points[[image_col]])))
  matched <- points
  matched$image_path_new <- pc_pick_images(
    points,
    pc_normalize_path(as.character(image_files), must_work = TRUE),
    image_root
  )

  matched$image_path_new <- pc_match_renamed(matched, as.character(image_files))

  missing_images <- matched |>
    dplyr::filter(is.na(.data$image_path_new)) |>
    dplyr::distinct(.data$image_file_match)

  if (nrow(missing_images) > 0L) {
    cli::cli_warn(
      "Could not match {nrow(missing_images)} image filename{?s}: {.field {missing_images$image_file_match}}"
    )
  }

  matched$image_path <- dplyr::coalesce(matched$image_path_new, matched$image_path)
  matched$image_file <- dplyr::coalesce(matched$image_file, matched$image_file_match)
  matched$image_id <- dplyr::coalesce(
    matched$image_id,
    tools::file_path_sans_ext(basename(matched$image_file))
  )

  info <- matched |>
    dplyr::filter(!is.na(.data$image_path)) |>
    dplyr::distinct(.data$image_path) |>
    dplyr::pull(.data$image_path) |>
    purrr::map_dfr(pc_get_image_info)

  if (nrow(info) == 0L) {
    info <- tibble::tibble(image_path = character(), image_width = integer(), image_height = integer())
  }

  matched <- matched |>
    dplyr::select(-dplyr::all_of("image_path_new")) |>
    dplyr::left_join(
      info |>
        dplyr::transmute(
          image_path_info = .data$image_path,
          image_width_new = .data$image_width,
          image_height_new = .data$image_height
        ),
      by = c("image_path" = "image_path_info")
    ) |>
    dplyr::mutate(
      image_width = dplyr::coalesce(.data$image_width_new, as.integer(.data$image_width)),
      image_height = dplyr::coalesce(.data$image_height_new, as.integer(.data$image_height))
    ) |>
    dplyr::select(-dplyr::all_of(c("image_width_new", "image_height_new", "image_file_match")))

  can_convert <- pc_has_columns(matched, c("cpce_x", "cpce_y", "cpce_width", "cpce_height", "image_width", "image_height"))
  if (can_convert) {
    converted <- convert_cpce_coords(matched)
    has_cpce <- !is.na(converted$x_px) & !is.na(converted$y_px)
    if (!"x_px" %in% names(matched)) matched$x_px <- NA_integer_
    if (!"y_px" %in% names(matched)) matched$y_px <- NA_integer_
    # CPCe coordinates are the source record, so pixel indices are always
    # recomputed from them for the matched image when possible.
    matched$x_px[has_cpce] <- converted$x_px[has_cpce]
    matched$y_px[has_cpce] <- converted$y_px[has_cpce]
  }

  pc_complete_point_columns(matched)
}
