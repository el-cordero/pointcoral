#' Cut a transect image into quadrats
#'
#' Cuts one long image, such as a photo mosaic, into equal quadrats that are
#' ready for labeling. Give either the number of quadrats or their width.
#'
#' @param image Path to the long image.
#' @param out_dir Folder for the quadrats.
#' @param quadrats Number of quadrats.
#' @param width Width of each quadrat. In centimeters when `px_per_cm` is given,
#'   otherwise in pixels.
#' @param gap Space to skip between quadrats, in the same unit as `width`.
#' @param px_per_cm Scale of the image; see [photo_scale()].
#' @param prefix Start of each file name. Defaults to the image name.
#' @param min_filled Skip quadrats with less than this share of real image.
#'   Mosaics often have plain black or white around the photos.
#' @param trim Whether to trim empty background along the sides of the transect
#'   first.
#'
#' @return A tibble with `quadrat`, `image_path`, the position in the image in
#'   pixels (`left` and `right` along it, `top` and `bottom` across it),
#'   `start_cm` when the scale is known, `filled`, and `saved`. The same table is
#'   saved as `quadrat_list.csv`.
#' @export
#'
#' @examples
#' img <- system.file("extdata", "H_211_E_U-1.jpg", package = "pointcoral")
#' cut_transect(img, file.path(tempdir(), "quadrats"), quadrats = 3)
cut_transect <- function(image, out_dir, quadrats = NULL, width = NULL, gap = 0,
                         px_per_cm = NULL, prefix = NULL, min_filled = 0.5, trim = TRUE) {
  if (is.null(quadrats) == is.null(width)) {
    cli::cli_abort("Give either {.arg quadrats} or {.arg width}.")
  }
  unit <- if (is.null(px_per_cm)) 1 else px_per_cm
  img <- pc_open_image(image)
  info <- magick::image_info(img)
  W <- info$width
  H <- info$height
  upright <- H > W
  long <- max(W, H)
  gap_px <- gap * unit
  w_px <- if (is.null(width)) (long - gap_px * (quadrats - 1)) / quadrats else width * unit
  if (w_px < 1) cli::cli_abort("The quadrats would be smaller than one pixel.")
  n <- if (is.null(width)) quadrats else floor((long + gap_px + 1e-6) / (w_px + gap_px))
  if (n < 1) cli::cli_abort("The image is shorter than one quadrat.")
  left <- floor((seq_len(n) - 1) * (w_px + gap_px))
  size <- floor(w_px)

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  if (is.null(prefix)) prefix <- tools::file_path_sans_ext(basename(image))
  digits <- max(2L, nchar(n))
  path <- file.path(out_dir, sprintf(paste0("%s_%0", digits, "d.jpg"), pc_file_name(prefix), seq_len(n)))
  filled <- numeric(n)
  top <- rep(0, n)
  bottom <- rep(if (upright) W else H, n)
  for (i in seq_len(n)) {
    geo <- if (upright) sprintf("%dx%d+0+%d", W, size, left[i]) else sprintf("%dx%d+%d+0", size, H, left[i])
    pc_count_pixels(3 * size * min(W, H))
    part <- magick::image_repage(magick::image_crop(img, geo))
    real <- pc_real_image(part)
    if (trim) {
      # Keep the band that is mostly real image. Mosaics often drift up or down
      # and leave empty background beside the photos.
      side <- if (upright) colMeans(real) else rowMeans(real)
      band <- range(c(which(side > 0.5), if (all(side <= 0.5)) c(1, length(side))))
      span <- if (upright) W else H
      from <- floor((band[1] - 1) / length(side) * span)
      to <- ceiling(band[2] / length(side) * span)
      top[i] <- from
      bottom[i] <- to
      geo <- if (upright) sprintf("%dx%d+%d+0", to - from, size, from) else sprintf("%dx%d+0+%d", size, to - from, from)
      part <- magick::image_repage(magick::image_crop(part, geo))
      real <- if (upright) real[, band[1]:band[2], drop = FALSE] else real[band[1]:band[2], , drop = FALSE]
    }
    filled[i] <- mean(real)
    if (filled[i] >= min_filled) {
      magick::image_write(part, path[i], format = "jpeg", quality = 93)
    }
  }
  out <- tibble::tibble(
    quadrat = seq_len(n), image_path = ifelse(filled >= min_filled, path, NA_character_),
    left = as.integer(left), right = as.integer(left + size),
    top = as.integer(top), bottom = as.integer(bottom),
    start_cm = if (is.null(px_per_cm)) NA_real_ else round(left / px_per_cm, 1),
    filled = round(filled, 2), saved = filled >= min_filled
  )
  if (any(!out$saved)) {
    cli::cli_inform("Skipped {sum(!out$saved)} quadrat{?s} that {?is/are} mostly empty background.")
  }
  pc_save_csv(out, file.path(out_dir, "quadrat_list.csv"))
  out
}

# TRUE where a small copy of the image is not plain black or white.
pc_real_image <- function(img) {
  d <- magick::image_data(magick::image_resize(magick::image_flatten(img), "150x150!"), "rgb")
  # unclass() keeps magick from reordering the values (channel, column, row).
  v <- array(as.integer(unclass(d)), dim(d))
  t(!((v[1, , ] <= 3 & v[2, , ] <= 3 & v[3, , ] <= 3) | (v[1, , ] >= 252 & v[2, , ] >= 252 & v[3, , ] >= 252)))
}

#' Plan where to place quadrats along a transect
#'
#' @param length_m Transect length in meters.
#' @param quadrats Number of quadrats.
#' @param width_m Width of the quadrat along the tape, in meters.
#' @param layout `"regular"` for even spacing with a random start, or
#'   `"random"` for random positions that do not overlap.
#' @param transects Names of the transects, or how many there are.
#' @param seed Random seed.
#' @param file Optional field sheet to write. Use `.csv` for a table or `.html`
#'   for a page to print.
#'
#' @return A tibble with `transect`, `quadrat`, `start_m`, and `end_m`.
#' @export
#'
#' @examples
#' plan_quadrats(length_m = 10, quadrats = 5, width_m = 0.7, transects = c("A", "B"))
plan_quadrats <- function(length_m, quadrats, width_m, layout = c("regular", "random"),
                          transects = 1, seed = 1, file = NULL) {
  layout <- match.arg(layout)
  if (quadrats * width_m > length_m + 1e-9) {
    cli::cli_abort("{quadrats} quadrat{?s} of {width_m} m do not fit on {length_m} m.")
  }
  if (is.numeric(transects) && length(transects) == 1L) transects <- paste("Transect", seq_len(transects))
  free <- length_m - quadrats * width_m
  out <- withr_seed(seed, dplyr::bind_rows(lapply(transects, function(t) {
    start <- if (layout == "regular") {
      step <- length_m / quadrats
      stats::runif(1) * (step - width_m) + (seq_len(quadrats) - 1) * step
    } else {
      # Uniform over all arrangements that do not overlap.
      sort(stats::runif(quadrats)) * free + (seq_len(quadrats) - 1) * width_m
    }
    tibble::tibble(
      transect = as.character(t), quadrat = seq_len(quadrats),
      start_m = floor(start * 100) / 100, end_m = floor(start * 100) / 100 + width_m
    )
  })))
  if (!is.null(file)) {
    if (tolower(tools::file_ext(file)) == "html") {
      sheet <- data.frame(
        Transect = out$transect, Quadrat = out$quadrat,
        `Start (m)` = sprintf("%.2f", out$start_m), `End (m)` = sprintf("%.2f", out$end_m),
        `Photo number` = "", `Depth` = "", Notes = "", check.names = FALSE
      )
      writeLines(pc_html_page(
        "Quadrat field sheet",
        c(
          sprintf("<p>%s placement, %d quadrats of %s m on %s m. Seed %s.</p>", layout, quadrats, width_m, length_m, seed),
          "<p>Date ____________ &nbsp; Site ____________ &nbsp; Diver ____________</p>",
          pc_html_table(sheet)
        )
      ), file, useBytes = TRUE)
    } else {
      pc_save_csv(out, file)
    }
  }
  out
}

#' Set the scale of a photo and measure on it
#'
#' `photo_scale()` turns a known length, such as the side of the quadrat frame,
#' into pixels per centimeter. `measure_length()` and `measure_area()` use that
#' scale. In pointcoralstudio you do all three by clicking on the photo.
#'
#' Measurements are of the flat image. They are accurate for features at the same
#' distance from the camera as the object used to set the scale.
#'
#' @param x,y Pixel positions. Two points for `photo_scale()`, the corners along
#'   a path for `measure_length()`, or the outline for `measure_area()`.
#' @param cm Real distance between the two points, in centimeters.
#' @param px_per_cm Scale of the photo.
#'
#' @return Pixels per centimeter, centimeters, or square centimeters.
#' @export
#'
#' @examples
#' scale <- photo_scale(x = c(100, 1100), y = c(50, 50), cm = 50)
#' measure_length(c(0, 200), c(0, 0), scale)
#' measure_area(c(0, 200, 200, 0), c(0, 0, 100, 100), scale)
photo_scale <- function(x, y, cm) {
  if (length(x) != 2L || length(y) != 2L) cli::cli_abort("Give exactly two points.")
  if (!is.finite(cm) || cm <= 0) cli::cli_abort("{.arg cm} must be greater than 0.")
  d <- sqrt(diff(x)^2 + diff(y)^2)
  if (d == 0) cli::cli_abort("The two points are in the same place.")
  d / cm
}

#' @rdname photo_scale
#' @export
measure_length <- function(x, y, px_per_cm) {
  sum(sqrt(diff(x)^2 + diff(y)^2)) / px_per_cm
}

#' @rdname photo_scale
#' @export
measure_area <- function(x, y, px_per_cm) {
  if (length(x) < 3L) cli::cli_abort("An outline needs at least three points.")
  n <- length(x)
  j <- c(2:n, 1L)
  abs(sum(x * y[j] - x[j] * y)) / 2 / px_per_cm^2
}

#' Outline and measure features on project photos
#'
#' `add_measurement()` saves a line or an outline that you drew on a photo.
#' `update_measurement()` changes one, and `remove_measurement()` deletes it.
#' Everything is kept in `3_points/measurements.csv` and written with the
#' results.
#'
#' You do not need a scale to draw. Without one, the results say that no scale
#' was set and give the size in pixels, and for areas also as a share of the
#' photo. When you set a scale later with `set_photo_scale()`, the lengths and
#' areas already on those photos are filled in.
#'
#' @param project A project.
#' @param image_id Photo. `set_photo_scale()` accepts several.
#' @param px_per_cm Scale in pixels per centimeter; see [photo_scale()]. Use
#'   `NA` to remove a scale.
#' @param kind `"length"` or `"area"`.
#' @param x,y Pixel positions of the corners.
#' @param name Your own name for it, such as a colony number.
#' @param label Label of what was outlined, such as a species code.
#' @param measure_id Number of the measurement.
#'
#' @return The project.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Measure_Example"))
#' project <- add_photos(project, system.file("extdata", package = "pointcoral"))
#' project <- add_measurement(
#'   project, "H_211_E_U-1", "area",
#'   x = c(100, 340, 340, 100), y = c(80, 80, 200, 200), name = "Colony 1"
#' )
#' project$measurements[c("name", "value", "percent_of_photo")]
#'
#' # The area is filled in once the photo has a scale.
#' project <- set_photo_scale(project, "H_211_E_U-1", px_per_cm = 12)
#' project$measurements[c("name", "value", "unit")]
set_photo_scale <- function(project, image_id, px_per_cm) {
  at <- match(image_id, project$photos$image_id)
  if (anyNA(at)) cli::cli_abort("Not in this project: {.val {image_id[is.na(at)]}}.")
  if (any(!is.na(px_per_cm) & (!is.finite(px_per_cm) | px_per_cm <= 0))) {
    cli::cli_abort("{.arg px_per_cm} must be greater than 0.")
  }
  project$photos$px_per_cm[at] <- as.numeric(px_per_cm)
  project <- pc_remeasure(project, image_id)
  pc_save(project, c("photos", "measurements"))
  project
}

#' @rdname set_photo_scale
#' @export
add_measurement <- function(project, image_id, kind = c("length", "area"), x, y, name = NA_character_, label = NA_character_) {
  kind <- match.arg(kind)
  if (!image_id %in% project$photos$image_id) cli::cli_abort("Not in this project: {.val {image_id}}.")
  pc_check_corners(kind, x, y)
  id <- max(0L, project$measurements$measure_id) + 1L
  project$measurements <- dplyr::bind_rows(project$measurements, tibble::tibble(
    measure_id = id, image_id = image_id, kind = kind, label = as.character(label), name = as.character(name),
    x_px = paste(round(x, 1), collapse = ";"), y_px = paste(round(y, 1), collapse = ";"),
    time = format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  ))
  project <- pc_remeasure(project, image_id)
  pc_save(project, "measurements")
  project
}

#' @rdname set_photo_scale
#' @export
update_measurement <- function(project, measure_id, x = NULL, y = NULL, name = NULL, label = NULL) {
  at <- match(measure_id, project$measurements$measure_id)
  if (length(at) != 1L || is.na(at)) cli::cli_abort("There is no measurement {.val {measure_id}} in this project.")
  if (is.null(x) != is.null(y)) cli::cli_abort("Give both {.arg x} and {.arg y}.")
  if (!is.null(x)) {
    pc_check_corners(project$measurements$kind[at], x, y)
    project$measurements$x_px[at] <- paste(round(x, 1), collapse = ";")
    project$measurements$y_px[at] <- paste(round(y, 1), collapse = ";")
  }
  if (!is.null(name)) project$measurements$name[at] <- as.character(name)
  if (!is.null(label)) project$measurements$label[at] <- as.character(label)
  project$measurements$time[at] <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  project <- pc_remeasure(project, project$measurements$image_id[at])
  pc_save(project, "measurements")
  project
}

#' @rdname set_photo_scale
#' @export
remove_measurement <- function(project, measure_id) {
  project$measurements <- project$measurements[!project$measurements$measure_id %in% measure_id, ]
  pc_save(project, "measurements")
  project
}

pc_check_corners <- function(kind, x, y) {
  need <- if (kind == "area") 3L else 2L
  if (length(x) != length(y) || length(x) < need || !all(is.finite(c(x, y)))) {
    cli::cli_abort("{if (kind == 'area') 'An area' else 'A length'} needs at least {need} corners, each with {.arg x} and {.arg y}.")
  }
}

# Sizes always follow from the corners and the current scale of the photo.
pc_remeasure <- function(project, image_id = NULL) {
  m <- pc_conform(project$measurements, pc_measure_cols)
  todo <- if (is.null(image_id)) seq_len(nrow(m)) else which(m$image_id %in% image_id)
  at <- match(m$image_id, project$photos$image_id)
  for (i in todo) {
    x <- pc_split_num(m$x_px[i])
    y <- pc_split_num(m$y_px[i])
    area <- m$kind[i] == "area"
    k <- project$photos$px_per_cm[at[i]]
    size <- if (area) measure_area(x, y, 1) else measure_length(x, y, 1)
    m$size_px[i] <- round(size, 1)
    m$percent_of_photo[i] <- if (area) round(100 * size / (project$photos$image_width[at[i]] * project$photos$image_height[at[i]]), 3) else NA_real_
    m$px_per_cm[i] <- k
    m$value[i] <- round(size / if (area) k^2 else k, 3)
    m$unit[i] <- if (area) "cm2" else "cm"
  }
  project$measurements <- m
  project
}

pc_split_num <- function(x) as.numeric(strsplit(x, ";", fixed = TRUE)[[1]])
