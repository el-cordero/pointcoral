#' Summarize point counts and percent cover
#'
#' Counts point labels by grouping variables and returns percent cover within
#' each group.
#'
#' @section Which points count:
#' Points are dropped from both the numerator and the denominator when their
#' label is missing, when `include_in_analysis` is `FALSE` (set by the
#' crosswalk, for example for tape, wand, and shadow), or when their label is
#' listed in `exclude`. Percentages therefore sum to 100 within each group.
#' `n_points` is the number of retained points and `n_excluded` the number
#' dropped.
#'
#' @section Aggregating across images:
#' When `unit` (default `"image_id"`) is present and is not one of the `by`
#' columns, cover is first computed for each unit and then averaged across
#' units within each group. `percent` is that mean, with `sd_percent`,
#' `se_percent` (standard deviation divided by the square root of `n_units`),
#' and `n_units`. `percent_pooled` gives the percentage of all retained points
#' in the group for comparison. Treating images as the replicate is the usual
#' design for photoquadrat surveys; set `unit = NULL` to pool points instead.
#'
#' With `complete = TRUE`, every class observed anywhere in the retained data
#' appears in every group, with zero counts where it was not recorded, so
#' means and standard errors include the zeros.
#'
#' @param points A tidy point table.
#' @param by Grouping columns. Missing columns are ignored.
#' @param class_col Class/label column to summarize.
#' @param exclude Optional class labels (values of `class_col`) to drop from
#'   the summary and its denominators.
#' @param use_include Whether to drop rows where `include_in_analysis` is
#'   `FALSE`.
#' @param unit Sampling-unit column averaged within groups, or `NULL` to pool
#'   points.
#' @param complete Whether to add zero-count rows for classes absent from a
#'   group.
#'
#' @return A summary tibble with `n`, `n_points`, `n_excluded`, and `percent`;
#'   aggregated summaries also contain `n_units`, `sd_percent`, `se_percent`,
#'   and `percent_pooled`.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' pts <- read_cpce_file(cpc)
#' summarize_points(pts, by = "image_id", class_col = "raw_label")
summarize_points <- function(points,
                             by = c("site", "transect", "image_id"),
                             class_col = "major_category",
                             exclude = NULL,
                             use_include = TRUE,
                             unit = "image_id",
                             complete = TRUE) {
  points <- tibble::as_tibble(points)
  class_col <- pc_resolve_label_col(points, preferred = class_col, arg = "class_col")
  pc_require_columns(points, class_col, "points")
  by <- pc_available_columns(points, by)

  aggregate <- !is.null(unit) && unit %in% names(points) && !unit %in% by

  retained <- pc_retained_points(points, class_col, exclude = exclude, use_include = use_include)
  points$.pc_keep <- retained

  group_cols <- if (aggregate) c(by, unit) else by

  totals <- points |>
    dplyr::group_by(dplyr::across(dplyr::all_of(group_cols))) |>
    dplyr::summarise(
      n_points = sum(.data$.pc_keep),
      n_excluded = sum(!.data$.pc_keep),
      .groups = "drop"
    )

  kept <- points[points$.pc_keep, , drop = FALSE]
  counts <- kept |>
    dplyr::count(dplyr::across(dplyr::all_of(c(group_cols, class_col))), name = "n")

  if (isTRUE(complete) && nrow(kept) > 0L) {
    classes <- sort(unique(as.character(kept[[class_col]])))
    grid <- totals[totals$n_points > 0, group_cols, drop = FALSE]
    grid <- tidyr_crossing(grid, class_col, classes)
    counts <- pc_left_join(grid, counts, by = c(group_cols, class_col))
    counts$n <- dplyr::coalesce(counts$n, 0L)
  }

  unit_summary <- counts |>
    pc_left_join(totals, by = group_cols) |>
    dplyr::mutate(percent = ifelse(.data$n_points > 0, .data$n / .data$n_points * 100, NA_real_))

  if (!aggregate) {
    return(
      unit_summary |>
        dplyr::select(dplyr::all_of(c(by, class_col, "n", "n_points", "n_excluded", "percent"))) |>
        dplyr::arrange(dplyr::across(dplyr::all_of(c(by, class_col))))
    )
  }

  group_totals <- totals |>
    dplyr::filter(.data$n_points > 0) |>
    dplyr::group_by(dplyr::across(dplyr::all_of(by))) |>
    dplyr::summarise(
      n_units = dplyr::n(),
      group_points = sum(.data$n_points),
      group_excluded = sum(.data$n_excluded),
      .groups = "drop"
    )

  unit_summary |>
    dplyr::group_by(dplyr::across(dplyr::all_of(c(by, class_col)))) |>
    dplyr::summarise(
      n = sum(.data$n),
      mean_percent = mean(.data$percent),
      sd_percent = if (dplyr::n() > 1L) stats::sd(.data$percent) else NA_real_,
      .groups = "drop"
    ) |>
    pc_left_join(group_totals, by = by) |>
    dplyr::transmute(
      dplyr::across(dplyr::all_of(c(by, class_col))),
      n = .data$n,
      n_points = .data$group_points,
      n_excluded = .data$group_excluded,
      n_units = .data$n_units,
      percent = .data$mean_percent,
      sd_percent = .data$sd_percent,
      se_percent = .data$sd_percent / sqrt(.data$n_units),
      percent_pooled = .data$n / .data$n_points * 100
    ) |>
    dplyr::arrange(dplyr::across(dplyr::all_of(c(by, class_col))))
}

# Rows that enter percent-cover calculations.
pc_retained_points <- function(points, class_col, exclude = NULL, use_include = TRUE) {
  labels <- as.character(points[[class_col]])
  keep <- !is.na(labels) & labels != ""
  if (isTRUE(use_include) && "include_in_analysis" %in% names(points)) {
    keep <- keep & pc_bool(points$include_in_analysis, default = TRUE)
  }
  if (!is.null(exclude)) {
    keep <- keep & !labels %in% exclude
  }
  keep
}

# left_join() that treats an empty `by` as "attach the single row of y".
pc_left_join <- function(x, y, by) {
  if (length(by) == 0L) {
    if (nrow(y) == 0L) {
      for (col in names(y)) x[[col]] <- rep(y[[col]][NA_integer_], nrow(x))
      return(x)
    }
    return(dplyr::bind_cols(x, y[rep(1L, nrow(x)), , drop = FALSE]))
  }
  dplyr::left_join(x, y, by = by)
}

# Cross every row of `grid` with every class label.
tidyr_crossing <- function(grid, class_col, classes) {
  if (ncol(grid) == 0L) {
    out <- tibble::tibble(.pc_class = classes)
  } else {
    idx <- rep(seq_len(nrow(grid)), each = length(classes))
    out <- grid[idx, , drop = FALSE]
    out$.pc_class <- rep(classes, times = nrow(grid))
  }
  names(out)[names(out) == ".pc_class"] <- class_col
  out
}

#' Summarize points at image level
#'
#' @inheritParams summarize_points
#'
#' @return An image-level summary tibble.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' summarize_images(read_cpce_file(cpc), class_col = "raw_label")
summarize_images <- function(points,
                             class_col = "major_category",
                             exclude = NULL,
                             use_include = TRUE,
                             complete = TRUE) {
  summarize_points(
    points,
    by = c("site", "transect", "image_id"),
    class_col = class_col,
    exclude = exclude,
    use_include = use_include,
    unit = NULL,
    complete = complete
  )
}

#' Summarize points at transect level
#'
#' Mean image-level cover per transect, with its standard deviation and
#' standard error across images. Requires a populated `transect` column; see
#' [add_image_metadata()].
#'
#' @inheritParams summarize_points
#'
#' @return A transect-level summary tibble.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' pts <- add_image_metadata(
#'   read_cpce_file(cpc),
#'   pattern = "^(.*)-([0-9]+)$", fields = c("transect", "frame")
#' )
#' summarize_transects(pts, class_col = "raw_label")
summarize_transects <- function(points,
                                class_col = "major_category",
                                exclude = NULL,
                                use_include = TRUE,
                                unit = "image_id",
                                complete = TRUE) {
  pc_warn_if_no_structure(points, "transect")
  summarize_points(
    points,
    by = c("site", "transect"),
    class_col = class_col,
    exclude = exclude,
    use_include = use_include,
    unit = unit,
    complete = complete
  )
}

#' Summarize points at site level
#'
#' Mean image-level cover per site, with its standard deviation and standard
#' error across images. Use `unit = "transect"` to average transect means
#' instead when transects are the replicate.
#'
#' @inheritParams summarize_points
#'
#' @return A site-level summary tibble.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' summarize_sites(read_cpce_file(cpc), class_col = "raw_label")
summarize_sites <- function(points,
                            class_col = "major_category",
                            exclude = NULL,
                            use_include = TRUE,
                            unit = "image_id",
                            complete = TRUE) {
  pc_warn_if_no_structure(points, "site")
  summarize_points(
    points,
    by = "site",
    class_col = class_col,
    exclude = exclude,
    use_include = use_include,
    unit = unit,
    complete = complete
  )
}

pc_warn_if_no_structure <- function(points, col) {
  if (!pc_col_has_values(points, col)) {
    cli::cli_warn(c(
      "{.field {col}} is missing for every point, so all images are summarized as one group.",
      "i" = "Add sampling structure with {.fn add_image_metadata}."
    ))
  }
  invisible(NULL)
}

#' Write ecological summary tables
#'
#' Writes image-, transect-, and site-level summaries for one or more class
#' columns, plus a class lookup table when possible. Transect and site tables
#' are skipped when that column is empty.
#'
#' @param points A tidy point table.
#' @param out_dir Output directory for summary CSV files.
#' @param class_cols Class columns to summarize.
#' @inheritParams summarize_points
#'
#' @return A named list of written file paths.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' pts <- read_cpce_file(cpc)
#' out_dir <- file.path(tempdir(), "pointcoral-summary-example")
#' write_summary_tables(pts, out_dir, class_cols = "raw_label")
write_summary_tables <- function(points,
                                 out_dir,
                                 class_cols = c("major_category", "clean_label", "ml_class"),
                                 exclude = NULL,
                                 use_include = TRUE) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  points <- tibble::as_tibble(points)
  class_cols <- unique(class_cols)
  class_cols <- class_cols[vapply(class_cols, pc_col_has_values, logical(1), data = points)]
  if (length(class_cols) == 0L && pc_col_has_values(points, "raw_label")) {
    class_cols <- "raw_label"
  }

  if (length(class_cols) == 0L) {
    cli::cli_abort("None of {.arg class_cols} were present in {.arg points}.")
  }

  has_transect <- pc_col_has_values(points, "transect")
  has_site <- pc_col_has_values(points, "site")
  paths <- list()

  for (i in seq_along(class_cols)) {
    class_col <- class_cols[i]
    suffix <- if (i == 1L) "" else paste0("_", pc_safe_slug(class_col))

    image_summary <- summarize_images(points, class_col = class_col, exclude = exclude, use_include = use_include)
    image_path <- file.path(out_dir, paste0("image_summary", suffix, ".csv"))
    readr::write_csv(image_summary, image_path)
    paths[[paste0("image_summary", suffix)]] <- image_path

    if (has_transect) {
      transect_summary <- summarize_transects(points, class_col = class_col, exclude = exclude, use_include = use_include)
      transect_path <- file.path(out_dir, paste0("transect_summary", suffix, ".csv"))
      readr::write_csv(transect_summary, transect_path)
      paths[[paste0("transect_summary", suffix)]] <- transect_path
    }

    if (has_site) {
      site_summary <- summarize_sites(points, class_col = class_col, exclude = exclude, use_include = use_include)
      site_path <- file.path(out_dir, paste0("site_summary", suffix, ".csv"))
      readr::write_csv(site_summary, site_path)
      paths[[paste0("site_summary", suffix)]] <- site_path
    }
  }

  lookup_col <- pc_resolve_label_col(points, preferred = "ml_class", arg = "class_col")
  if (pc_col_has_values(points, lookup_col)) {
    lookup <- make_class_lookup(points, class_col = lookup_col, id_col = "class_id")
    lookup_path <- file.path(out_dir, "class_lookup.csv")
    readr::write_csv(lookup, lookup_path)
    paths$class_lookup <- lookup_path
  }

  paths
}
