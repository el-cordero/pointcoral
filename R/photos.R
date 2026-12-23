#' Check photos before labeling
#'
#' Looks for photos that are dark, blurry, or repeated. The checks are simple
#' and only point out photos to look at. Nothing is removed.
#'
#' Sharpness is compared with the other photos in the set, because it depends on
#' the camera and the reef. Repeats are found by comparing small gray copies of
#' the photos, allowing for a slight shift, so two shots of the same spot are
#' reported even when the files differ.
#'
#' @param photos Folder of photos, or the paths of individual photos.
#' @param similar How alike two photos must be to be reported, from 0 to 1.
#'
#' @return A tibble with one row per photo: `brightness` (0 to 100),
#'   `sharpness`, `similar_to`, `similarity`, and `check`, which is empty when
#'   nothing stands out.
#' @export
#'
#' @examples
#' check_photos(system.file("extdata", package = "pointcoral"))
check_photos <- function(photos, similar = 0.8) {
  files <- pc_photo_paths(photos)
  grays <- lapply(files, function(f) tryCatch(pc_gray(f, 256), error = function(e) NULL))
  bad <- vapply(grays, is.null, logical(1))
  bright <- sharp <- rep(NA_real_, length(files))
  for (i in which(!bad)) {
    g <- grays[[i]]
    bright[i] <- 100 * mean(g)
    h <- nrow(g)
    w <- ncol(g)
    lap <- 4 * g[2:(h - 1), 2:(w - 1)] - g[1:(h - 2), 2:(w - 1)] - g[3:h, 2:(w - 1)] -
      g[2:(h - 1), 1:(w - 2)] - g[2:(h - 1), 3:w]
    sharp[i] <- 100 * stats::sd(lap) / max(stats::sd(g), 1e-6)
  }

  small <- lapply(grays, function(g) if (is.null(g)) NULL else pc_shrink(g, 24L, 36L))
  best <- rep(0, length(files))
  twin <- rep(NA_integer_, length(files))
  idx <- which(!bad)
  if (length(idx) > 1L) {
    # Compare close neighbors, plus any pair that already looks alike without
    # shifting. This keeps large projects fast.
    m <- vapply(small[idx], as.vector, numeric(24 * 36))
    alike <- suppressWarnings(stats::cor(m))
    alike[!is.finite(alike)] <- 0
    pair <- which(upper.tri(alike) & (alike > 0.6 | abs(row(alike) - col(alike)) <= 3), arr.ind = TRUE)
    for (k in seq_len(nrow(pair))) {
      a <- idx[pair[k, 1]]
      b <- idx[pair[k, 2]]
      s <- pc_best_shift_cor(small[[a]], small[[b]])
      if (s > best[b]) {
        best[b] <- s
        twin[b] <- a
      }
      if (s > best[a]) {
        best[a] <- s
        twin[a] <- b
      }
    }
  }
  is_twin <- best >= similar
  low <- stats::median(sharp, na.rm = TRUE) * 0.5
  msg <- vapply(seq_along(files), function(i) {
    paste(c(
      if (bad[i]) "cannot be opened",
      if (!bad[i] && bright[i] < 12) "very dark",
      if (!bad[i] && bright[i] > 85) "very bright",
      if (!bad[i] && sharp[i] < low) "may be blurry",
      if (is_twin[i]) "looks like another photo"
    ), collapse = ", ")
  }, character(1))
  tibble::tibble(
    photo = basename(files), path = files,
    brightness = round(bright, 1), sharpness = round(sharp, 1),
    similar_to = ifelse(is_twin, basename(files)[twin], NA_character_),
    similarity = ifelse(is_twin, round(best, 2), NA_real_),
    check = msg
  )
}

pc_photo_paths <- function(photos) {
  if (inherits(photos, "pointcoral_project")) {
    photos <- photos$photos$image_path
    photos <- photos[!is.na(photos)]
  }
  if (is.data.frame(photos)) photos <- photos$image_path
  if (length(photos) == 1L && dir.exists(photos)) photos <- pc_natural_sort(pc_list_photos(photos))
  if (length(photos) == 0L) cli::cli_abort("No photos found.")
  missing <- photos[!file.exists(photos)]
  if (length(missing) > 0L) cli::cli_abort("Photo not found: {.file {utils::head(missing, 5)}}")
  photos
}

# Read a photo at reduced size. JPEG files decode much faster this way.
pc_read_small <- function(path, width) {
  ext <- tolower(tools::file_ext(path))
  img <- if (ext %in% c("jpg", "jpeg")) {
    pc_open_image(path, defines = c("jpeg:size" = sprintf("%dx%d", width * 2L, width * 2L)))
  } else {
    pc_open_image(path)
  }
  magick::image_resize(img, sprintf("%dx", width))
}

# Gray values from 0 to 1 as a rows by columns matrix.
pc_gray <- function(path, width = 256L) {
  img <- pc_read_small(path, as.integer(width))
  d <- magick::image_data(img, "gray")
  t(matrix(as.integer(d[1, , ]), nrow = dim(d)[2])) / 255
}

pc_shrink <- function(g, h, w) {
  r <- ceiling(seq_len(nrow(g)) * h / nrow(g))
  c <- ceiling(seq_len(ncol(g)) * w / ncol(g))
  a <- rowsum(g, r) / as.vector(table(r))
  t(rowsum(t(a), c) / as.vector(table(c)))
}

pc_best_shift_cor <- function(a, b, reach = 5L) {
  best <- 0
  h <- nrow(a)
  w <- ncol(a)
  for (dy in -2:2) {
    for (dx in -reach:reach) {
      ra <- max(1, 1 + dy):min(h, h + dy)
      ca <- max(1, 1 + dx):min(w, w + dx)
      s <- suppressWarnings(stats::cor(as.vector(a[ra, ca]), as.vector(b[ra - dy, ca - dx])))
      if (is.finite(s) && s > best) best <- s
    }
  }
  best
}

#' Correct the color of underwater photos
#'
#' Water removes red light first, which leaves photos blue or green. This
#' stretches each color channel to the range it should cover. It makes photos
#' easier to label. It does not recover true colors, so do not measure color from
#' the result.
#'
#' Corrected photos are always saved as copies. The size is unchanged, so points
#' still line up.
#'
#' @param photos Folder of photos, or paths.
#' @param out_dir Folder for the corrected copies.
#' @param strength From 0 (no change) to 1 (full correction).
#'
#' @return Paths of the corrected copies.
#' @export
#'
#' @examples
#' photo <- system.file("extdata", "H_211_E_U-1.jpg", package = "pointcoral")
#' correct_color(photo, file.path(tempdir(), "corrected"), strength = 0.8)
correct_color <- function(photos, out_dir, strength = 1) {
  if (strength < 0 || strength > 1) cli::cli_abort("{.arg strength} must be between 0 and 1.")
  files <- pc_photo_paths(photos)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  if (any(pc_normalize_path(dirname(files)) == pc_normalize_path(out_dir))) {
    cli::cli_abort("Choose an {.arg out_dir} that is not the folder of the original photos.")
  }
  bad <- character()
  out <- vapply(files, function(f) {
    to <- file.path(out_dir, paste0(tools::file_path_sans_ext(basename(f)), "_corrected.jpg"))
    img <- tryCatch(pc_open_image(f), error = function(e) NULL)
    if (is.null(img)) {
      bad <<- c(bad, basename(f))
      return(NA_character_)
    }
    magick::image_write(pc_correct_image(img, strength), to, format = "jpeg", quality = 93)
    to
  }, character(1), USE.NAMES = FALSE)
  pc_warn_unreadable(bad)
  out[!is.na(out)]
}

# One damaged photo should not stop work on the others.
pc_warn_unreadable <- function(bad) {
  if (length(bad) > 0L) {
    cli::cli_warn("{length(bad)} photo{?s} could not be opened and {?was/were} skipped: {.val {bad}}.")
  }
}

pc_correct_image <- function(img, strength = 1) {
  small <- magick::image_data(magick::image_resize(img, "400x"), "rgb")
  for (k in 1:3) {
    v <- as.integer(small[k, , ])
    q <- stats::quantile(v, c(0.005, 0.995), names = FALSE) / 255 * 100
    lo <- q[1] * strength
    hi <- 100 - (100 - q[2]) * strength
    # Limit the stretch so that a channel with almost no signal is not turned
    # into noise.
    hi <- max(hi, lo + 20)
    img <- magick::image_level(img, black_point = lo, white_point = hi, channel = c("Red", "Green", "Blue")[k])
  }
  img
}
