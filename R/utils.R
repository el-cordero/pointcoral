# Internal helpers ---------------------------------------------------------

pc_image_extensions <- c(
  ".jpg", ".jpeg", ".png", ".tif", ".tiff",
  ".JPG", ".JPEG", ".PNG", ".TIF", ".TIFF"
)

pc_point_columns <- c(
  "project_id", "site", "transect", "survey_date", "image_id",
  "image_file", "image_path", "point_id", "cpce_x", "cpce_y",
  "cpce_width", "cpce_height", "image_width", "image_height",
  "x_px", "y_px", "raw_code", "raw_label", "full_label",
  "clean_label", "label_class", "major_category", "ml_class",
  "class_id", "reviewer", "notes"
)

# File written into every directory produced by write_pointcoral_dataset().
# read_cpce_folder() skips any directory that contains it so that a second run
# never re-imports pointcoral's own tables.
pc_output_marker <- ".pointcoral_output"

# Basenames written by pointcoral that read_cpce_folder() must never import.
pc_output_file_pattern <- paste0(
  "^(points_raw|points_clean|labels(_train|_val|_test)?|class_lookup|",
  "crosswalk_check|validation_report|label_summary|coralnet_points|",
  "manifest|patch_manifest|overlay_manifest|split_check|",
  "(image|transect|site)_summary(_.*)?)\\.csv$"
)

# Return `y` when `x` is empty or a single missing value. Unlike base R's
# `%||%` (R >= 4.4), this also treats `NA` as missing.
pc_or <- function(x, y) {
  if (length(x) == 0L || (length(x) == 1L && is.na(x))) y else x
}

pc_normalize_path <- function(path, must_work = FALSE) {
  if (length(path) == 0 || all(is.na(path))) {
    return(path)
  }

  out <- normalizePath(path, winslash = "/", mustWork = must_work)
  out[is.na(path)] <- NA_character_
  out
}

pc_safe_slug <- function(x) {
  x <- as.character(x)
  x <- stringr::str_replace_all(x, "[^A-Za-z0-9_-]+", "_")
  x <- stringr::str_replace_all(x, "_+", "_")
  x <- stringr::str_replace_all(x, "^_|_$", "")
  dplyr::if_else(is.na(x) | x == "", "missing", x)
}

pc_bool <- function(x, default = TRUE) {
  if (is.logical(x)) {
    return(dplyr::coalesce(x, default))
  }

  x_chr <- tolower(trimws(as.character(x)))
  out <- dplyr::case_when(
    x_chr %in% c("true", "t", "yes", "y", "1", "include", "included") ~ TRUE,
    x_chr %in% c("false", "f", "no", "n", "0", "exclude", "excluded") ~ FALSE,
    TRUE ~ default
  )
  out
}

pc_read_table <- function(path, na = c("", "NA")) {
  ext <- tolower(tools::file_ext(path))

  out <- switch(ext,
    csv = readr::read_csv(path, na = na, show_col_types = FALSE),
    tsv = readr::read_tsv(path, na = na, show_col_types = FALSE),
    txt = readr::read_delim(path, delim = "\t", na = na, show_col_types = FALSE),
    xls = readxl::read_excel(path, na = na),
    xlsx = readxl::read_excel(path, na = na),
    cli::cli_abort("Unsupported table extension: {.file {path}}")
  )

  janitor::clean_names(tibble::as_tibble(out))
}

pc_parse_csv_line <- function(line) {
  out <- utils::read.csv(
    text = line,
    header = FALSE,
    stringsAsFactors = FALSE,
    check.names = FALSE,
    colClasses = "character",
    na.strings = character()
  )
  as.character(out[1, ])
}

pc_path_parts <- function(path) {
  path <- gsub("\\\\", "/", as.character(path))
  unlist(strsplit(path, "/", fixed = TRUE), use.names = FALSE)
}

pc_extract_image_metadata_from_path <- function(path) {
  parts <- pc_path_parts(path)
  image_file <- basename(gsub("\\\\", "/", path))
  image_id <- tools::file_path_sans_ext(image_file)

  # Legacy CPCe projects often store images as .../<site>/<depth> meters/<image>.
  # Only a folder that looks like a depth ("48 meters", "48m") is used, and the
  # site is the folder directly above it. Anything else leaves site missing.
  depth_i <- grep("^\\s*[0-9.]+\\s*(m|meters?|metres?)\\s*$", parts, ignore.case = TRUE)
  depth_i <- if (length(depth_i) > 0) depth_i[length(depth_i)] else NA_integer_
  site <- if (!is.na(depth_i) && depth_i > 1) parts[depth_i - 1] else NA_character_
  depth_m <- if (!is.na(depth_i)) {
    suppressWarnings(as.numeric(stringr::str_extract(parts[depth_i], "[0-9.]+")))
  } else {
    NA_real_
  }

  tibble::tibble(
    image_file = image_file,
    image_id = image_id,
    site = site,
    depth_m = depth_m,
    cpce_image_path = path
  )
}

# TRUE when a file is empty or is mostly NUL bytes, as damaged files often are.
pc_is_blank_file <- function(path) {
  n <- file.size(path)
  if (is.na(n) || n == 0) {
    return(TRUE)
  }
  mean(readBin(path, "raw", n = min(n, 1e5)) == as.raw(0)) > 0.5
}

pc_looks_like_table <- function(path) {
  if (pc_is_blank_file(path)) {
    return(FALSE)
  }
  x <- tryCatch(readLines(path, n = 5L, warn = FALSE), error = function(e) character())
  x <- iconv(x, from = "", to = "UTF-8", sub = "")
  length(x) > 1L && all(grepl("\t", x[1:2]))
}

# Width and height in pixels. JPEG and PNG headers are read directly, which is
# much faster than decoding the whole photo.
pc_image_size <- function(path) {
  size <- tryCatch(pc_header_size(path), error = function(e) NULL)
  if (!is.null(size)) {
    return(size)
  }
  info <- magick::image_info(pc_open_image(path))
  c(as.integer(info$width[1]), as.integer(info$height[1]))
}

pc_header_size <- function(path) {
  con <- file(path, "rb")
  on.exit(close(con))
  int2 <- function(x) as.integer(x[1]) * 256L + as.integer(x[2])
  head <- readBin(con, "raw", 2L)
  if (identical(head, as.raw(c(0x89, 0x50)))) {
    rest <- readBin(con, "raw", 22L)
    v <- as.numeric(rest[15:22])
    w <- sum(v[1:4] * 256^(3:0))
    h <- sum(v[5:8] * 256^(3:0))
    return(as.integer(c(w, h)))
  }
  if (!identical(head, as.raw(c(0xff, 0xd8)))) {
    return(NULL)
  }
  repeat {
    m <- readBin(con, "raw", 1L)
    if (length(m) == 0L) return(NULL)
    if (m != as.raw(0xff)) next
    while (length(m) == 1L && m == as.raw(0xff)) m <- readBin(con, "raw", 1L)
    if (length(m) == 0L) return(NULL)
    code <- as.integer(m)
    if (code %in% c(0x01, 0xd0:0xd9)) next
    len <- int2(readBin(con, "raw", 2L))
    if (code %in% setdiff(0xc0:0xcf, c(0xc4, 0xc8, 0xcc))) {
      v <- readBin(con, "raw", 5L)
      return(c(int2(v[4:5]), int2(v[2:3])))
    }
    seek(con, len - 2L, origin = "current")
  }
}

pc_get_image_info <- function(path) {
  if (is.na(path) || !file.exists(path)) {
    return(tibble::tibble(
      image_path = as.character(path),
      image_width = NA_integer_,
      image_height = NA_integer_,
      image_ok = FALSE,
      image_error = ifelse(is.na(path), "missing path", "file does not exist")
    ))
  }

  tryCatch(
    {
      size <- pc_image_size(path)
      tibble::tibble(
        image_path = pc_normalize_path(path, must_work = TRUE),
        image_width = size[1],
        image_height = size[2],
        image_ok = TRUE,
        image_error = NA_character_
      )
    },
    error = function(e) {
      tibble::tibble(
        image_path = pc_normalize_path(path, must_work = FALSE),
        image_width = NA_integer_,
        image_height = NA_integer_,
        image_ok = FALSE,
        image_error = conditionMessage(e)
      )
    }
  )
}

pc_find_sibling_image <- function(cpc_path) {
  base <- tools::file_path_sans_ext(cpc_path)
  candidates <- paste0(base, pc_image_extensions)
  hit <- candidates[file.exists(candidates)]
  if (length(hit) == 0) {
    return(NA_character_)
  }
  pc_normalize_path(hit[1], must_work = TRUE)
}

pc_complete_point_columns <- function(points) {
  points <- tibble::as_tibble(points)
  missing <- setdiff(pc_point_columns, names(points))

  for (col in missing) {
    points[[col]] <- switch(col,
      point_id = NA_integer_,
      cpce_x = NA_real_,
      cpce_y = NA_real_,
      cpce_width = NA_real_,
      cpce_height = NA_real_,
      image_width = NA_integer_,
      image_height = NA_integer_,
      x_px = NA_integer_,
      y_px = NA_integer_,
      class_id = NA_integer_,
      survey_date = as.Date(NA),
      NA_character_
    )
  }

  front <- intersect(pc_point_columns, names(points))
  rest <- setdiff(names(points), front)
  points[, c(front, rest), drop = FALSE]
}

pc_require_columns <- function(data, cols, arg = "data") {
  missing <- setdiff(cols, names(data))
  if (length(missing) > 0) {
    cli::cli_abort(
      "{.arg {arg}} is missing required column{?s}: {.field {missing}}."
    )
  }
  invisible(data)
}

pc_has_columns <- function(data, cols) {
  all(cols %in% names(data))
}

pc_available_columns <- function(data, cols) {
  intersect(cols, names(data))
}

pc_col_has_values <- function(data, col) {
  col %in% names(data) &&
    any(!is.na(data[[col]]) & as.character(data[[col]]) != "")
}

pc_resolve_label_col <- function(data,
                                 preferred = "ml_class",
                                 candidates = c(
                                   "ml_class", "major_category", "clean_label",
                                   "full_label", "raw_label", "raw_code"
                                 ),
                                 arg = "class_col",
                                 inform = FALSE) {
  data <- tibble::as_tibble(data)

  if (!is.null(preferred) && pc_col_has_values(data, preferred)) {
    return(preferred)
  }

  fallback <- candidates[vapply(candidates, pc_col_has_values, logical(1), data = data)]
  if (length(fallback) > 0L) {
    fallback <- fallback[1]
    if (isTRUE(inform) && !is.null(preferred) && !identical(preferred, fallback)) {
      cli::cli_inform(c(
        "Using {.field {fallback}} as the label column.",
        "i" = "{.field {preferred}} is missing or empty. This is expected for a bare CPCe workflow without a crosswalk."
      ))
    }
    return(fallback)
  }

  cli::cli_abort(c(
    "Could not find a usable label column in {.arg data}.",
    "i" = "Tried {.field {unique(c(preferred, candidates))}}.",
    "i" = "Bare CPCe workflows need at least {.field raw_label} or {.field raw_code}."
  ))
}

# Pixel convention -------------------------------------------------------------
#
# pointcoral stores x_px/y_px as 0-based pixel indices: column 0 is the left
# edge, row 0 is the top edge, and valid values are 0..(width - 1) and
# 0..(height - 1). This matches CoralNet, magick crop offsets, and most Python
# image libraries. A continuous position exactly on the right/bottom border is
# assigned to the last pixel; positions clearly outside the image stay outside
# so validation can report them.
pc_pixel_index <- function(position, size, slack = 1e-6) {
  idx <- floor(position)
  on_edge <- !is.na(idx) & !is.na(size) & position >= size & position <= size + slack
  idx[on_edge] <- size[on_edge] - 1
  as.integer(idx)
}

# Class IDs ------------------------------------------------------------------

pc_read_class_lookup <- function(class_lookup) {
  if (is.null(class_lookup)) {
    return(NULL)
  }
  if (is.character(class_lookup) && length(class_lookup) == 1L) {
    class_lookup <- pc_read_table(class_lookup)
  }
  lookup <- tibble::as_tibble(class_lookup)
  if (!"label" %in% names(lookup)) {
    alt <- intersect(c("ml_class", "class", "class_name", "name"), names(lookup))
    if (length(alt) == 0L) {
      cli::cli_abort("{.arg class_lookup} must contain {.field label} and {.field class_id} columns.")
    }
    lookup$label <- lookup[[alt[1]]]
  }
  pc_require_columns(lookup, c("label", "class_id"), "class_lookup")
  lookup$label <- as.character(lookup$label)
  lookup$class_id <- suppressWarnings(as.integer(lookup$class_id))
  pc_validate_class_lookup(lookup, arg = "class_lookup")
  lookup
}

pc_validate_class_lookup <- function(lookup, arg = "class_lookup") {
  if (any(is.na(lookup$label) | lookup$label == "")) {
    cli::cli_abort("{.arg {arg}} contains missing labels.")
  }
  if (any(is.na(lookup$class_id))) {
    cli::cli_abort("{.arg {arg}} contains missing or non-integer {.field class_id} values.")
  }
  dup_label <- unique(lookup$label[duplicated(lookup$label)])
  if (length(dup_label) > 0L) {
    cli::cli_abort("{.arg {arg}} maps these labels to more than one ID: {.val {dup_label}}.")
  }
  dup_id <- unique(lookup$class_id[duplicated(lookup$class_id)])
  if (length(dup_id) > 0L) {
    cli::cli_abort("{.arg {arg}} assigns these class IDs to more than one label: {.val {dup_id}}.")
  }
  invisible(lookup)
}

pc_add_class_ids <- function(points, class_col, id_col = "class_id", class_lookup = NULL) {
  points <- tibble::as_tibble(points)
  pc_require_columns(points, class_col, "points")

  if (!is.null(class_lookup)) {
    lookup <- pc_read_class_lookup(class_lookup)
    labels <- as.character(points[[class_col]])
    ids <- lookup$class_id[match(labels, lookup$label)]
    unknown <- unique(labels[!is.na(labels) & labels != "" & is.na(ids)])
    if (length(unknown) > 0L) {
      cli::cli_abort(c(
        "{length(unknown)} label{?s} {?is/are} missing from {.arg class_lookup} (column {.field {class_col}}).",
        "i" = "Missing: {.val {utils::head(unknown, 10)}}",
        "i" = "Add them to the lookup or drop those rows before exporting."
      ))
    }
    points[[id_col]] <- as.integer(ids)
    return(points)
  }

  lookup <- make_class_lookup(points, class_col = class_col, id_col = id_col)
  if (nrow(lookup) == 0L) {
    if (!id_col %in% names(points)) points[[id_col]] <- NA_integer_
    return(points)
  }

  points[[id_col]] <- as.integer(lookup$class_id[match(as.character(points[[class_col]]), lookup$label)])
  points
}

pc_make_unique_file <- function(path) {
  if (!file.exists(path)) {
    return(path)
  }

  ext <- tools::file_ext(path)
  stem <- tools::file_path_sans_ext(path)
  i <- 2L
  repeat {
    candidate <- paste0(stem, "_", i, ifelse(ext == "", "", paste0(".", ext)))
    if (!file.exists(candidate)) {
      return(candidate)
    }
    i <- i + 1L
  }
}

pc_mark_output_dir <- function(dir) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  marker <- file.path(dir, pc_output_marker)
  if (!file.exists(marker)) {
    writeLines(
      c(
        "This folder was written by the pointcoral R package.",
        "read_cpce_folder() skips folders containing this file."
      ),
      marker
    )
  }
  invisible(marker)
}

# Masks ------------------------------------------------------------------------

# Integer offsets (dx, dy) and squared distances for a filled disk.
pc_disk_offsets <- function(radius) {
  radius <- as.integer(radius)
  grid <- expand.grid(dx = seq.int(-radius, radius), dy = seq.int(-radius, radius))
  grid$d2 <- grid$dx^2 + grid$dy^2
  grid[grid$d2 <= radius^2, , drop = FALSE]
}

# Paint point disks into a mask using 0-based pixel indices x0/y0. Each pixel
# takes the class of the nearest point within `radius` (ties go to the earlier
# point), so the result does not depend on row order. Also returns the number
# of pixels within reach of points that carry different classes.
pc_paint_disks <- function(mask, x0, y0, class_id, radius) {
  h <- nrow(mask)
  w <- ncol(mask)
  offsets <- pc_disk_offsets(radius)
  best_d2 <- matrix(Inf, nrow = h, ncol = w)
  first_class <- matrix(NA_integer_, nrow = h, ncol = w)
  conflict <- matrix(FALSE, nrow = h, ncol = w)

  for (i in seq_along(x0)) {
    if (is.na(x0[i]) || is.na(y0[i]) || is.na(class_id[i])) next
    cols <- x0[i] + 1L + offsets$dx
    rows <- y0[i] + 1L + offsets$dy
    keep <- cols >= 1L & cols <= w & rows >= 1L & rows <= h
    if (!any(keep)) next
    idx <- cbind(rows[keep], cols[keep])
    d2 <- offsets$d2[keep]
    cid <- as.integer(class_id[i])

    prior <- first_class[idx]
    conflict[idx] <- conflict[idx] | (!is.na(prior) & prior != cid)
    unclaimed <- is.na(prior)
    if (any(unclaimed)) first_class[idx[unclaimed, , drop = FALSE]] <- cid

    closer <- d2 < best_d2[idx]
    if (any(closer)) {
      win <- idx[closer, , drop = FALSE]
      best_d2[win] <- d2[closer]
      mask[win] <- cid
    }
  }

  list(mask = mask, n_conflict_pixels = as.integer(sum(conflict)))
}

pc_write_png_mask <- function(mask, path) {
  if (any(is.na(mask)) || any(mask < 0L | mask > 255L)) {
    cli::cli_abort("Mask values must be integers from 0 to 255 for 8-bit PNG output.")
  }
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  png::writePNG(matrix(as.numeric(mask) / 255, nrow = nrow(mask)), target = path)
  path
}

pc_read_png_mask <- function(path) {
  img <- png::readPNG(path)
  if (length(dim(img)) == 3) {
    img <- img[, , 1]
  }
  mask <- as.integer(round(img * 255))
  dim(mask) <- dim(img)
  mask
}

# Rotation tag of a JPEG (1 when there is none). Point count programs place
# points on the photo as stored, so browsers must not apply this tag.
pc_jpeg_rotation <- function(path) {
  b <- readBin(path, "raw", 65536L)
  at <- grepRaw(as.raw(c(0x45, 0x78, 0x69, 0x66, 0, 0)), b, fixed = TRUE)
  if (length(at) == 0L || at + 14L > length(b)) {
    return(1L)
  }
  t <- at + 6L
  little <- b[t] == as.raw(0x49)
  num <- function(pos, n) {
    v <- as.integer(b[pos + seq_len(n) - 1L])
    if (little) v <- rev(v)
    sum(v * 256^(n - seq_len(n)))
  }
  dir <- t + num(t + 4L, 4L)
  if (is.na(dir) || dir + 2L > length(b)) {
    return(1L)
  }
  for (i in seq_len(num(dir, 2L))) {
    e <- dir + 2L + (i - 1L) * 12L
    if (e + 12L > length(b)) break
    if (num(e, 2L) == 274L) {
      return(as.integer(num(e + 8L, 2L)))
    }
  }
  1L
}

# Pictures opened with magick live outside R's own memory. R does not see how
# large they are, so in a long run old ones pile up until ImageMagick reaches
# its limit and stalls. This counts the pixels opened since the last cleanup and
# asks R to let go of the old pictures after every 100 million.
pc_picture_memory <- new.env(parent = emptyenv())
pc_picture_memory$pixels <- 0

pc_count_pixels <- function(n) {
  pc_picture_memory$pixels <- pc_picture_memory$pixels + n
  if (pc_picture_memory$pixels > 1e8) {
    gc(verbose = FALSE)
    pc_picture_memory$pixels <- 0
  }
  invisible()
}

pc_open_image <- function(path, ...) {
  img <- magick::image_read(path, ...)[1]
  info <- magick::image_info(img)
  # Resizing and cropping make further copies, so count each picture twice.
  pc_count_pixels(2 * info$width * info$height)
  img
}

`%|na|%` <- function(x, y) if (is.null(x) || length(x) == 0L || is.na(x[1])) y else x

# Failed copies leave files that are empty or start with zeros.
pc_is_damaged_photo <- function(path) {
  vapply(path, function(f) {
    if (is.na(f) || !file.exists(f)) {
      return(FALSE)
    }
    b <- readBin(f, "raw", 16L)
    length(b) == 0L || all(b == as.raw(0))
  }, logical(1), USE.NAMES = FALSE)
}
