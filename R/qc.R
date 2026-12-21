#' Plot CPCe points on an image
#'
#' Draws point halos and labels on an image and returns a `magick-image` object.
#'
#' @param image_path Path to an image.
#' @param points Point rows for that image.
#' @param label_col Column to use for text labels.
#' @param point_size Point radius in pixels.
#'
#' @return A `magick-image` overlay.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
#' plot_points_on_image(pts$image_path[1], pts[1:5, ], label_col = "raw_label")
plot_points_on_image <- function(image_path,
                                 points,
                                 label_col = "ml_class",
                                 point_size = 8) {
  points <- tibble::as_tibble(points)
  pc_require_columns(points, c("x_px", "y_px"), "points")
  label_col <- pc_resolve_label_col(points, preferred = label_col, arg = "label_col")

  if (!label_col %in% names(points)) {
    cli::cli_abort("{.arg points} does not contain label column {.field {label_col}}.")
  }
  if (!file.exists(image_path)) {
    cli::cli_abort("Image does not exist: {.file {image_path}}")
  }

  img <- magick::image_read(image_path)
  info <- magick::image_info(img)
  tmp <- tempfile(fileext = ".png")
  oldpar <- NULL
  device_open <- FALSE

  grDevices::png(tmp, width = info$width[1], height = info$height[1], bg = "white")
  device_open <- TRUE
  oldpar <- graphics::par(no.readonly = TRUE)
  on.exit(
    {
      if (isTRUE(device_open)) {
        if (!is.null(oldpar)) {
          graphics::par(oldpar)
        }
        grDevices::dev.off()
      }
      unlink(tmp)
    },
    add = TRUE
  )

  graphics::par(mar = c(0, 0, 0, 0))
  graphics::plot.new()
  graphics::plot.window(
    xlim = c(0, info$width[1]),
    ylim = c(info$height[1], 0),
    xaxs = "i",
    yaxs = "i"
  )
  graphics::rasterImage(grDevices::as.raster(img), 0, info$height[1], info$width[1], 0)

  ok <- !is.na(points$x_px) & !is.na(points$y_px)
  points <- points[ok, , drop = FALSE]
  # x_px/y_px are 0-based pixel indices; draw at the pixel centre.
  cx <- points$x_px + 0.5
  cy <- points$y_px + 0.5

  if (nrow(points) > 0L) {
    graphics::symbols(
      x = cx,
      y = cy,
      circles = rep(point_size * 1.8, nrow(points)),
      inches = FALSE,
      add = TRUE,
      fg = "white",
      bg = NA,
      lwd = 3
    )
    graphics::symbols(
      x = cx,
      y = cy,
      circles = rep(point_size, nrow(points)),
      inches = FALSE,
      add = TRUE,
      fg = "red",
      bg = NA,
      lwd = 2
    )

    point_labels <- if ("point_id" %in% names(points)) points$point_id else seq_len(nrow(points))
    labels <- paste0(point_labels, ":", points[[label_col]])
    label_cex <- max(0.75, min(2.2, point_size / 7))
    # Labels sit to the right of a point, or to the left near the right edge.
    label_width <- graphics::strwidth(labels, cex = label_cex, font = 2)
    left <- cx + point_size + 3 + label_width > info$width[1]
    lx <- ifelse(left, cx - point_size - 3, cx + point_size + 3)
    ly <- pmax(cy - point_size - 3, abs(graphics::strheight("X", cex = label_cex)))
    pos <- ifelse(left, 2, 4)
    graphics::text(lx, ly, labels = labels, col = "black", cex = label_cex, font = 2, pos = pos)
    graphics::text(lx, ly, labels = labels, col = "yellow", cex = label_cex * 0.96, font = 2, pos = pos)
  }

  graphics::par(oldpar)
  oldpar <- NULL
  grDevices::dev.off()
  device_open <- FALSE
  out <- magick::image_read(tmp)
  unlink(tmp)
  out
}

#' Write QC overlays for point annotations
#'
#' Writes one overlay image per source image.
#'
#' @param points A tidy point table.
#' @param image_root Image root used to match images when needed.
#' @param out_dir Output directory.
#' @param label_col Label column to draw.
#'
#' @return A manifest tibble of written overlays.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
#' write_qc_overlays(
#'   pts[1:5, ],
#'   image_root = example_dir,
#'   out_dir = file.path(tempdir(), "pointcoral-qc-example"),
#'   label_col = "raw_label"
#' )
write_qc_overlays <- function(points,
                              image_root,
                              out_dir,
                              label_col = "ml_class") {
  points <- tibble::as_tibble(points)
  if (!"image_path" %in% names(points) || all(is.na(points$image_path))) {
    points <- match_images(points, image_root = image_root)
  }
  label_col <- pc_resolve_label_col(points, preferred = label_col, arg = "label_col")
  pc_require_columns(points, c("image_path", "image_id", "x_px", "y_px", label_col), "points")

  overlay_dir <- file.path(out_dir, "overlays")
  dir.create(overlay_dir, recursive = TRUE, showWarnings = FALSE)

  valid_points <- points |>
    dplyr::filter(!is.na(.data$image_path))

  manifest <- valid_points |>
    split(valid_points$image_path) |>
    purrr::imap_dfr(function(df, image_path) {
      if (!file.exists(image_path)) {
        cli::cli_warn("Skipping QC overlay for missing image {.file {image_path}}.")
        return(tibble::tibble())
      }

      overlay <- plot_points_on_image(
        image_path = image_path,
        points = df,
        label_col = label_col
      )

      out_file <- file.path(overlay_dir, paste0(pc_safe_slug(df$image_id[1]), "_qc.jpg"))
      out_file <- pc_make_unique_file(out_file)
      magick::image_write(overlay, path = out_file, format = "jpeg", quality = 85)

      tibble::tibble(
        image_path = pc_normalize_path(image_path, must_work = TRUE),
        image_id = df$image_id[1],
        overlay_path = pc_normalize_path(out_file, must_work = TRUE),
        n_points = nrow(df),
        label_col = label_col
      )
    })

  manifest_path <- file.path(out_dir, "overlay_manifest.csv")
  readr::write_csv(manifest, manifest_path)
  manifest
}
