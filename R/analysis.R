#' Summarize notes such as disease and bleaching
#'
#' Many programs let experts attach a condition to a point. This reports how
#' often each condition occurs within each class, for example the percent of
#' coral points with a disease.
#'
#' @param points A point table.
#' @param by Grouping columns.
#' @param class_col Class column.
#' @param note_col Column with the notes.
#'
#' @return A tibble with `n` (points with the note), `n_class` (all points of
#'   that class), and `percent_of_class`.
#' @export
#'
#' @examples
#' pts <- data.frame(
#'   image_id = "a", label = c("Coral", "Coral", "Sand"),
#'   note = c("Bleached", NA, NA)
#' )
#' summarize_notes(pts, class_col = "label")
summarize_notes <- function(points, by = c("site", "transect"), class_col = "major_category", note_col = "note") {
  points <- tibble::as_tibble(points)
  class_col <- pc_resolve_label_col(points, preferred = class_col)
  pc_require_columns(points, note_col, "points")
  by <- pc_available_columns(points, by)
  points <- points[pc_retained_points(points, class_col), ]
  totals <- dplyr::count(points, dplyr::across(dplyr::all_of(c(by, class_col))), name = "n_class")
  noted <- points[!is.na(points[[note_col]]) & points[[note_col]] != "", ]
  noted |>
    dplyr::count(dplyr::across(dplyr::all_of(c(by, class_col, note_col))), name = "n") |>
    pc_left_join(totals, by = c(by, class_col)) |>
    dplyr::mutate(percent_of_class = 100 * .data$n / .data$n_class)
}

#' Calculate diversity
#'
#' Counts points per class within each group and returns richness and three
#' common indices. The Shannon index uses the natural logarithm, as CPCe does.
#'
#' @param points A point table.
#' @param by Grouping columns.
#' @param class_col Class column. Use species labels for species diversity.
#' @param only Optional classes to keep, for example only corals. Values are
#'   matched in `only_col`.
#' @param only_col Column that `only` refers to.
#'
#' @return A tibble with `n_points`, `richness`, `shannon`, `evenness`
#'   (Shannon divided by its maximum), and `simpson` (one minus the sum of
#'   squared proportions).
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' summarize_diversity(read_cpce_file(cpc), by = "image_id", class_col = "raw_label")
summarize_diversity <- function(points, by = c("site", "transect"), class_col = "clean_label",
                                only = NULL, only_col = "major_category") {
  points <- tibble::as_tibble(points)
  class_col <- pc_resolve_label_col(points, preferred = class_col)
  by <- pc_available_columns(points, by)
  points <- points[pc_retained_points(points, class_col), ]
  if (!is.null(only)) {
    pc_require_columns(points, only_col, "points")
    points <- points[points[[only_col]] %in% only, ]
  }
  points |>
    dplyr::count(dplyr::across(dplyr::all_of(c(by, class_col))), name = "n") |>
    dplyr::group_by(dplyr::across(dplyr::all_of(by))) |>
    dplyr::summarise(
      n_points = sum(.data$n),
      richness = dplyr::n(),
      shannon = -sum(.data$n / sum(.data$n) * log(.data$n / sum(.data$n))),
      simpson = 1 - sum((.data$n / sum(.data$n))^2),
      .groups = "drop"
    ) |>
    dplyr::mutate(evenness = ifelse(.data$richness > 1, .data$shannon / log(.data$richness), NA_real_), .before = "simpson")
}

#' Estimate how many photos and points a survey needs
#'
#' Uses data you already have to predict the standard error of mean cover for
#' different numbers of photos and points per photo. The variation between
#' photos is separated from the error that comes from counting a limited number
#' of points.
#'
#' The estimate treats photos as independent samples of the area. If your photos
#' are clustered along a few transects, the real error will be larger.
#'
#' @param points A point table.
#' @param class Class of interest.
#' @param class_col Class column.
#' @param photos,points_per_photo Survey sizes to compare.
#'
#' @return A tibble with `photos`, `points_per_photo`, `se_percent`, and
#'   `ci95_percent` (half the width of an approximate 95 percent interval), in
#'   percent cover. The pilot mean is in the `"cover"` attribute.
#' @export
#'
#' @examples
#' ex <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_folder(ex, recursive = FALSE)
#' plan_sample_size(pts, "S", class_col = "raw_label", photos = c(10, 20, 40))
plan_sample_size <- function(points, class, class_col = "major_category",
                             photos = c(5, 10, 20, 30, 50), points_per_photo = c(25, 50, 100, 200)) {
  s <- summarize_images(points, class_col = class_col)
  col <- setdiff(names(s), c("site", "transect", "image_id", "n", "n_points", "n_excluded", "percent"))[1]
  s <- s[s[[col]] == class, ]
  if (nrow(s) == 0L) cli::cli_abort("{.val {class}} does not occur in these points.")
  if (nrow(s) < 2L) cli::cli_abort("At least two photos are needed.")
  p <- s$percent / 100
  k <- s$n_points
  # Mean binomial variance, corrected so that it is unbiased for each photo.
  within <- mean(ifelse(k > 1, p * (1 - p) / (k - 1), 0))
  between <- max(0, stats::var(p) - within)
  unit <- mean(ifelse(k > 1, p * (1 - p) * k / (k - 1), 0))
  out <- expand.grid(photos = photos, points_per_photo = points_per_photo)
  out$se_percent <- 100 * sqrt((between + unit / out$points_per_photo) / out$photos)
  out$ci95_percent <- stats::qt(0.975, pmax(out$photos - 1, 1)) * out$se_percent
  out <- tibble::as_tibble(out)
  attr(out, "cover") <- 100 * mean(p)
  out
}
