#' Make a contact sheet
#'
#' Shows many photos on one page, in order, with or without their points.
#'
#' @param photos Folder, paths, a data frame with `image_path` and `image_id`,
#'   or a project.
#' @param file Image to write (`.jpg` or `.png`).
#' @param points Optional point table to draw.
#' @param columns Photos per row.
#' @param width Width of each photo in pixels.
#' @param label_col Column used to color the points.
#' @param colors Optional named vector of colors for the labels.
#'
#' @return The path of the image.
#' @export
#'
#' @examples
#' plot_contact_sheet(
#'   system.file("extdata", package = "pointcoral"),
#'   file.path(tempdir(), "sheet.jpg"), columns = 2, width = 300
#' )
plot_contact_sheet <- function(photos, file, points = NULL, columns = 5, width = 400,
                               label_col = "label", colors = NULL) {
  ph <- pc_photo_table(photos)
  if (inherits(photos, "pointcoral_project") && is.null(points)) {
    points <- project_points(photos)
    colors <- stats::setNames(photos$labels$color, photos$labels$label)
  }
  n <- nrow(ph)
  columns <- min(columns, n)
  rows <- ceiling(n / columns)
  tiles <- lapply(ph$image_path, pc_read_or_blank, width = as.integer(width))
  hs <- vapply(tiles, function(t) as.integer(magick::image_info(t)$height), integer(1))
  cell_h <- max(hs) + 26L
  gap <- 10L
  W <- columns * (width + gap) + gap
  H <- rows * (cell_h + gap) + gap
  pc_draw_canvas(file, W, H, "white", function() {
    for (i in seq_len(n)) {
      x <- gap + ((i - 1) %% columns) * (width + gap)
      y <- gap + ((i - 1) %/% columns) * (cell_h + gap)
      graphics::rasterImage(grDevices::as.raster(tiles[[i]]), x, y + 26 + hs[i], x + width, y + 26)
      graphics::text(x, y + 13, ph$image_id[i], adj = c(0, 0.5), cex = 1)
      if (!is.null(points)) {
        p <- points[points$image_id == ph$image_id[i] & !is.na(points$x_px), ]
        k <- width / ph$image_width[i]
        pc_draw_dots(x + (p$x_px + 0.5) * k, y + 26 + (p$y_px + 0.5) * k, p, label_col, colors)
      }
    }
  })
}

# A gray tile stands in for a photo that cannot be opened.
pc_read_or_blank <- function(path, width) {
  tryCatch(pc_read_small(path, width), error = function(e) {
    pc_warn_unreadable(basename(path))
    magick::image_blank(width, round(width * 2 / 3), "gray80")
  })
}

pc_photo_table <- function(photos) {
  if (inherits(photos, "pointcoral_project")) photos <- photos$photos
  if (!is.data.frame(photos)) {
    f <- pc_photo_paths(photos)
    photos <- tibble::tibble(image_path = f, image_id = tools::file_path_sans_ext(basename(f)))
  }
  photos <- tibble::as_tibble(photos)
  if (!"image_id" %in% names(photos)) photos$image_id <- tools::file_path_sans_ext(basename(photos$image_path))
  photos <- photos[!is.na(photos$image_path), ]
  pc_photo_paths(photos$image_path)
  if (!"image_width" %in% names(photos) || anyNA(photos$image_width)) {
    # A photo that cannot be opened gets an ordinary 3 by 2 shape.
    s <- lapply(photos$image_path, function(f) tryCatch(pc_image_size(f), error = function(e) c(3000L, 2000L)))
    photos$image_width <- vapply(s, `[`, integer(1), 1)
    photos$image_height <- vapply(s, `[`, integer(1), 2)
  }
  photos
}

pc_draw_canvas <- function(file, W, H, bg, draw) {
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  if (tolower(tools::file_ext(file)) == "png") {
    grDevices::png(file, width = W, height = H, bg = bg)
  } else {
    grDevices::jpeg(file, width = W, height = H, bg = bg, quality = 90)
  }
  tryCatch(
    {
      graphics::par(mar = c(0, 0, 0, 0))
      graphics::plot.new()
      graphics::plot.window(xlim = c(0, W), ylim = c(H, 0), xaxs = "i", yaxs = "i")
      draw()
    },
    finally = grDevices::dev.off()
  )
  file
}

pc_draw_dots <- function(x, y, p, label_col, colors, cex = 1) {
  if (length(x) == 0L) {
    return(invisible())
  }
  lab <- if (label_col %in% names(p)) as.character(p[[label_col]]) else rep(NA_character_, nrow(p))
  if (is.null(colors)) {
    u <- sort(unique(lab))
    colors <- stats::setNames(pc_palette(length(u)), u)
  }
  col <- unname(colors[lab])
  col[is.na(col)] <- "white"
  graphics::points(x, y, pch = 21, bg = col, col = "black", cex = cex)
}

#' Arrange photos along a transect
#'
#' Lays photos side by side in order, as a strip. With `match = TRUE`,
#' pointcoral also compares each photo with the next one and overlaps them where
#' it finds a clear match. It would rather miss a match than make a wrong one, so
#' many neighbors stay edge to edge. You can change `x` and `y` yourself, or drag
#' photos in pointcoralstudio.
#'
#' A strip is a picture of the transect, not a map. Photos are moved but not
#' warped, so features will not line up perfectly where the reef has relief.
#'
#' @param photos Folder, paths, a data frame with `image_path` and `image_id`,
#'   or a project. Photos are used in the order given.
#' @param height Height of each photo in the strip, in pixels.
#' @param match Whether to look for overlap between neighbors.
#'
#' @return A tibble with one row per photo: `x`, `y`, `width`, `height` in strip
#'   pixels, and `placed_by` (`"edge"` or `"match"`).
#' @export
#'
#' @examples
#' strip <- arrange_strip(system.file("extdata", package = "pointcoral"), height = 200)
#' strip[c("image_id", "x", "y", "width", "height")]
arrange_strip <- function(photos, height = 600, match = FALSE) {
  ph <- pc_photo_table(photos)
  out <- tibble::tibble(
    image_id = ph$image_id, image_path = ph$image_path,
    image_width = ph$image_width, image_height = ph$image_height,
    width = as.integer(round(ph$image_width * height / ph$image_height)),
    height = as.integer(height), x = 0L, y = 0L, placed_by = "edge", match_score = NA_real_
  )
  if (nrow(out) < 2L) {
    return(out)
  }
  pairs <- NULL
  way <- 1
  if (match) {
    grays <- lapply(ph$image_path, function(f) tryCatch(pc_gray(f, width = 200L), error = function(e) matrix(0, 2, 2)))
    pairs <- lapply(2:nrow(out), function(i) pc_match_pair(grays[[i - 1]], grays[[i]]))
    strength <- function(side) sum(vapply(pairs, function(p) if (is.null(p[[side]])) 0 else p[[side]]$score, numeric(1)))
    if (strength("left") > strength("right")) way <- -1
  }
  for (i in 2:nrow(out)) {
    dx <- if (way == 1) out$width[i - 1] else -out$width[i]
    dy <- 0
    m <- pairs[[i - 1]][[if (way == 1) "right" else "left"]]
    if (!is.null(m)) {
      dx <- m$dx * out$width[i - 1]
      dy <- m$dy * out$height[i - 1]
      out$placed_by[i] <- "match"
      out$match_score[i] <- round(m$score, 1)
    }
    out$x[i] <- out$x[i - 1] + as.integer(round(dx))
    out$y[i] <- out$y[i - 1] + as.integer(round(dy))
  }
  out$x <- out$x - min(out$x)
  out$y <- out$y - min(out$y)
  out
}

# Find how far photo b sits from photo a along the transect, using normalized
# cross-correlation on photos 200 pixels wide with uneven light removed.
#
# The search is limited to shifts of at least 35 percent of a photo along the
# transect and at most 30 percent across it. A match must be strong for the area
# it covers (score) and clearly better than the next best position (margin). The
# limits were set on 148 neighboring and 121 non-neighboring pairs of real reef
# photos: they gave no false match among the pairs that cannot overlap.
pc_match_pair <- function(a, b, min_score = 30, min_margin = 1.25) {
  h <- min(nrow(a), nrow(b))
  w <- min(ncol(a), ncol(b))
  if (h < 40 || w < 40) {
    return(NULL)
  }
  even <- function(g) {
    g <- pc_box_blur(g[seq_len(h), seq_len(w)], 2L)
    d <- g - pc_box_blur(g, 12L)
    d / sqrt(pc_box_blur(d^2, 12L) + 1e-4)
  }
  H <- stats::nextn(2 * h)
  W <- stats::nextn(2 * w)
  f <- function(g) {
    m <- matrix(0, H, W)
    m[seq_len(h), seq_len(w)] <- g
    stats::fft(m)
  }
  back <- function(x) Re(stats::fft(x, inverse = TRUE)) / (H * W)
  a <- even(a)
  b <- even(b)
  one <- f(matrix(1, h, w))
  area <- back(one * Conj(one))
  ncc <- back(f(a) * Conj(f(b))) /
    sqrt(pmax(back(f(a^2) * Conj(one)), 1e-6) * pmax(back(one * Conj(f(b^2))), 1e-6))
  dx <- col(ncc) - 1L
  dx[dx > W / 2] <- dx[dx > W / 2] - W
  dy <- row(ncc) - 1L
  dy[dy > H / 2] <- dy[dy > H / 2] - H
  usable <- area >= 0.05 * h * w & abs(dy) <= 0.3 * h
  score <- ncc * sqrt(pmax(area, 0))

  # Photos may run left to right or right to left, so report both.
  one_way <- function(way) {
    s <- ifelse(usable & way * dx >= 0.35 * w, score, 0)
    i <- which.max(s)
    top <- s[i]
    near <- abs(dx - dx[i]) <= 6 & abs(dy - dy[i]) <= 6
    s[near] <- 0
    margin <- top / max(s, 1e-6)
    if (top >= min_score && margin >= min_margin) {
      list(dx = dx[i] / w, dy = dy[i] / h, score = top)
    }
  }
  list(right = one_way(1), left = one_way(-1))
}

pc_box_blur <- function(g, r) {
  run <- function(m) {
    n <- nrow(m)
    s <- rbind(0, apply(m, 2, cumsum))
    lo <- pmax(seq_len(n) - r, 1L)
    hi <- pmin(seq_len(n) + r, n)
    (s[hi + 1L, , drop = FALSE] - s[lo, , drop = FALSE]) / (hi - lo + 1)
  }
  t(run(t(run(g))))
}

#' Draw a strip and find points on it
#'
#' `draw_strip()` writes the strip as one image. `locate_on_strip()` gives the
#' strip position of every point and shows which points fall where two photos
#' overlap. Overlapping reef is counted twice, so consider dropping the points
#' with `repeated = TRUE` before you calculate cover.
#'
#' @param strip A layout from [arrange_strip()].
#' @param file Image to write (`.jpg` or `.png`).
#' @param points Optional point table.
#' @param label_col Column used to color the points.
#' @param colors Optional named vector of colors for the labels.
#' @param background Color behind the photos.
#'
#' @return `draw_strip()` returns the path. `locate_on_strip()` returns `points`
#'   with `strip_x`, `strip_y`, and `repeated`. A point is repeated when an
#'   earlier photo in the strip already covers its position. The share of the
#'   strip covered more than once is in the `"overlap_percent"` attribute.
#' @export
#'
#' @examples
#' ex <- system.file("extdata", package = "pointcoral")
#' strip <- arrange_strip(ex, height = 200)
#' draw_strip(strip, file.path(tempdir(), "strip.jpg"))
#' pts <- locate_on_strip(strip, read_cpce_folder(ex, image_root = ex, recursive = FALSE))
#' table(pts$repeated)
draw_strip <- function(strip, file, points = NULL, label_col = "label", colors = NULL, background = "white") {
  strip <- pc_zero_strip(strip)
  W <- max(strip$x + strip$width)
  H <- max(strip$y + strip$height)
  if (W > 32000) {
    cli::cli_abort(c(
      "This strip would be {W} pixels wide. Most programs cannot open images wider than 32,000.",
      "i" = "Use a smaller {.arg height} in {.fn arrange_strip}, or fewer photos."
    ))
  }
  pc_draw_canvas(file, W, H, background, function() {
    # Later photos go underneath, so the first photo of an overlap is on top.
    for (i in rev(seq_len(nrow(strip)))) {
      s <- strip[i, ]
      img <- magick::image_resize(pc_read_or_blank(s$image_path, s$width), sprintf("%dx%d!", s$width, s$height))
      graphics::rasterImage(grDevices::as.raster(img), s$x, s$y + s$height, s$x + s$width, s$y)
    }
    if (!is.null(points)) {
      p <- locate_on_strip(strip, points)
      pc_draw_dots(p$strip_x, p$strip_y, p, label_col, colors)
    }
  })
}

pc_zero_strip <- function(strip) {
  strip$x <- strip$x - min(strip$x)
  strip$y <- strip$y - min(strip$y)
  strip
}

#' @rdname draw_strip
#' @export
locate_on_strip <- function(strip, points) {
  strip <- pc_zero_strip(strip)
  points <- tibble::as_tibble(points)
  at <- match(points$image_id, strip$image_id)
  points <- points[!is.na(at) & !is.na(points$x_px), ]
  at <- match(points$image_id, strip$image_id)
  points$strip_x <- strip$x[at] + (points$x_px + 0.5) * strip$width[at] / strip$image_width[at]
  points$strip_y <- strip$y[at] + (points$y_px + 0.5) * strip$height[at] / strip$image_height[at]
  points$repeated <- FALSE
  for (i in seq_len(nrow(strip))) {
    s <- strip[i, ]
    points$repeated <- points$repeated | (at > i &
      points$strip_x >= s$x & points$strip_x < s$x + s$width &
      points$strip_y >= s$y & points$strip_y < s$y + s$height)
  }
  k <- max(1, max(strip$x + strip$width) / 2000)
  cover <- matrix(0L, ceiling(max(strip$y + strip$height) / k), ceiling(max(strip$x + strip$width) / k))
  for (i in seq_len(nrow(strip))) {
    r <- (floor(strip$y[i] / k) + 1):min(nrow(cover), floor((strip$y[i] + strip$height[i]) / k))
    c <- (floor(strip$x[i] / k) + 1):min(ncol(cover), floor((strip$x[i] + strip$width[i]) / k))
    cover[r, c] <- cover[r, c] + 1L
  }
  attr(points, "overlap_percent") <- 100 * sum(cover > 1L) / sum(cover > 0L)
  points
}
