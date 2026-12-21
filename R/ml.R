#' Make an ML-ready point-label table
#'
#' Creates a compact table suitable for patch classification or weakly
#' supervised segmentation workflows. Pixel coordinates are 0-based; see
#' [convert_cpce_coords()].
#'
#' Class IDs are assigned before rows with `include_in_ml = FALSE` are
#' removed, so excluding a class never renumbers the others. Pass
#' `class_lookup` to use a fixed, versioned mapping across datasets.
#'
#' @param points A tidy point table.
#' @param image_root Optional image root used to match image paths.
#' @param class_col Label column to use as the ML label.
#' @param class_lookup Optional data frame or CSV path with `label` and
#'   `class_id` columns, for example a `class_lookup.csv` written by an earlier
#'   run. Labels missing from the lookup cause an error.
#'
#' @return A tibble with `image_path`, `image_id`, `x_px`, `y_px`, `label`,
#'   `class_id`, `split`, and available metadata.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' make_ml_points(read_cpce_file(cpc), class_col = "raw_label")
make_ml_points <- function(points, image_root = NULL, class_col = "ml_class", class_lookup = NULL) {
  points <- tibble::as_tibble(points)
  if (!is.null(image_root)) {
    points <- match_images(points, image_root = image_root)
  }
  class_col <- pc_resolve_label_col(points, preferred = class_col, arg = "class_col")
  pc_require_columns(points, c("image_id", "x_px", "y_px", class_col), "points")

  points <- pc_add_class_ids(points, class_col = class_col, id_col = "class_id", class_lookup = class_lookup)

  if ("include_in_ml" %in% names(points)) {
    excluded <- sum(!pc_bool(points$include_in_ml), na.rm = TRUE)
    if (excluded > 0L) {
      cli::cli_inform("Excluding {excluded} point row{?s} where include_in_ml is false.")
    }
    points <- points[pc_bool(points$include_in_ml), , drop = FALSE]
  }

  if (!"split" %in% names(points)) {
    points$split <- NA_character_
  }
  if (!"image_path" %in% names(points)) {
    points$image_path <- NA_character_
  }

  metadata_cols <- pc_available_columns(
    points,
    c(
      "project_id", "site", "transect", "survey_date", "image_file",
      "point_id", "raw_code", "raw_label", "full_label", "clean_label",
      "label_class", "major_category", "split_unit",
      "reviewer", "notes"
    )
  )

  points |>
    dplyr::transmute(
      image_path = .data$image_path,
      image_id = .data$image_id,
      x_px = as.integer(.data$x_px),
      y_px = as.integer(.data$y_px),
      label = .data[[class_col]],
      class_id = as.integer(.data$class_id),
      split = .data$split,
      dplyr::across(dplyr::all_of(metadata_cols))
    )
}

#' Split ML points into train/validation/test sets
#'
#' Assigns split labels by image, transect, or site to avoid leakage. Splits are
#' reproducible with `seed`.
#'
#' Neighbouring photoquadrats along a transect often overlap or share
#' conditions, so an image-level split can place near-duplicate scenes in both
#' training and test data. Prefer `split_by = "transect"` (or `"site"`) once
#' that structure has been added with [add_image_metadata()]. The function
#' stops if the requested column is empty and warns when a split is empty or
#' when classes present in the data are missing from the validation or test
#' set.
#'
#' @param points A tidy point table.
#' @param split_by One of `"image"`, `"transect"`, or `"site"`.
#' @param train,val,test Split proportions.
#' @param seed Random seed.
#' @param class_col Label column used for the class-coverage check, or `NULL`
#'   to skip it.
#'
#' @return The input table with `split` and `split_unit` columns. The
#'   class-coverage table is attached as the `"split_check"` attribute.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_folder(example_dir, image_root = example_dir, recursive = FALSE)
#' split_ml_points(pts, split_by = "image", train = 0.5, val = 0, test = 0.5)
split_ml_points <- function(points,
                            split_by = c("image", "transect", "site"),
                            train = 0.7,
                            val = 0.15,
                            test = 0.15,
                            seed = 1,
                            class_col = "ml_class") {
  split_by <- match.arg(split_by)
  points <- tibble::as_tibble(points)
  if (!"split" %in% names(points)) {
    points$split <- NA_character_
  }

  props <- c(train = train, val = val, test = test)
  if (any(props < 0) || !isTRUE(all.equal(sum(props), 1))) {
    cli::cli_abort("Split proportions must be non-negative and sum to 1.")
  }

  unit <- switch(split_by,
    image = {
      pc_require_columns(points, "image_id", "points")
      points$image_id
    },
    transect = {
      pc_require_columns(points, "transect", "points")
      if (!pc_col_has_values(points, "transect")) {
        cli::cli_abort(c(
          "{.field transect} is empty, so a transect-level split is not possible.",
          "i" = "Add transects with {.fn add_image_metadata} or use {.code split_by = \"image\"}."
        ))
      }
      site <- if ("site" %in% names(points)) points$site else rep(NA_character_, nrow(points))
      out <- paste(site, points$transect, sep = "__")
      out[is.na(points$transect)] <- NA_character_
      out
    },
    site = {
      pc_require_columns(points, "site", "points")
      if (!pc_col_has_values(points, "site")) {
        cli::cli_abort(c(
          "{.field site} is empty, so a site-level split is not possible.",
          "i" = "Add sites with {.fn add_image_metadata}."
        ))
      }
      points$site
    }
  )

  points$split_unit <- as.character(unit)
  units <- sort(unique(stats::na.omit(points$split_unit)))
  if (length(units) == 0L) {
    cli::cli_abort("No non-missing split units found for split_by = {.val {split_by}}.")
  }
  n_missing <- sum(is.na(points$split_unit))
  if (n_missing > 0L) {
    cli::cli_warn("{n_missing} point row{?s} ha{?s/ve} no {.field {split_by}} and will not be assigned to a split.")
  }

  units <- withr_seed(seed, sample(units))
  n_units <- length(units)
  raw_counts <- props * n_units
  counts <- floor(raw_counts)
  remainder <- n_units - sum(counts)
  if (remainder > 0L) {
    add_to <- order(raw_counts - counts, decreasing = TRUE)[seq_len(remainder)]
    counts[add_to] <- counts[add_to] + 1L
  }

  empty <- names(props)[props > 0 & counts == 0]
  if (length(empty) > 0L) {
    cli::cli_warn(c(
      "Only {n_units} unit{?s} available for {.code split_by = \"{split_by}\"}; the {.val {empty}} split{?s} received none.",
      "i" = "Use more units, change the proportions, or define an external test set."
    ))
  }

  split_labels <- rep(names(counts), counts)
  split_table <- tibble::tibble(split_unit = units, split = split_labels)

  out <- points |>
    dplyr::left_join(split_table, by = "split_unit", suffix = c("", "_new")) |>
    dplyr::mutate(split = dplyr::coalesce(.data$split_new, .data$split)) |>
    dplyr::select(-dplyr::all_of("split_new"))

  check <- NULL
  if (!is.null(class_col) && any(vapply(c(class_col, "major_category", "raw_label"), pc_col_has_values, logical(1), data = out))) {
    label_col <- pc_resolve_label_col(out, preferred = class_col, arg = "class_col")
    check <- out |>
      dplyr::filter(!is.na(.data$split), !is.na(.data[[label_col]]), .data[[label_col]] != "") |>
      dplyr::count(label = .data[[label_col]], .data$split, name = "n")
    present <- unique(check$label)
    for (s in c("val", "test")) {
      if (props[[s]] > 0 && s %in% split_labels) {
        missing_cls <- setdiff(present, check$label[check$split == s])
        if (length(missing_cls) > 0L) {
          cli::cli_warn(c(
            "{length(missing_cls)} class{?es} {?is/are} absent from the {.val {s}} split (column {.field {label_col}}).",
            "i" = "{.val {utils::head(missing_cls, 8)}}"
          ))
        }
      }
    }
  }
  attr(out, "split_check") <- check
  out
}

# Evaluate `expr` with a fixed seed and restore the caller's RNG state.
withr_seed <- function(seed, expr) {
  old <- if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
    get(".Random.seed", envir = globalenv(), inherits = FALSE)
  } else {
    NULL
  }
  on.exit({
    if (is.null(old)) {
      if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
        rm(".Random.seed", envir = globalenv())
      }
    } else {
      assign(".Random.seed", old, envir = globalenv())
    }
  })
  set.seed(seed)
  expr
}

#' Extract point-centered image patches
#'
#' Extracts square image patches centered on CPCe points and writes a manifest.
#' The patch is centered on the 0-based pixel `(x_px, y_px)`; for an even
#' `patch_size` that pixel sits just right of and below the geometric center.
#'
#' @param points A tidy point table.
#' @param image_root Image root used to match images when `image_path` is absent.
#' @param out_dir Output patch directory.
#' @param patch_size Patch width/height in pixels.
#' @param class_col Class column used for folder names and labels.
#' @param edge `"skip"` skips points too close to an edge; `"pad"` pads images
#'   with black pixels before cropping.
#' @param class_lookup Optional fixed class lookup; see [make_ml_points()].
#'
#' @return A patch manifest tibble.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
#' out_dir <- file.path(tempdir(), "pointcoral-patches-example")
#' extract_point_patches(
#'   pts[1:3, ],
#'   image_root = example_dir,
#'   out_dir = out_dir,
#'   patch_size = 64,
#'   class_col = "raw_label",
#'   edge = "pad"
#' )
extract_point_patches <- function(points,
                                  image_root,
                                  out_dir,
                                  patch_size = 224,
                                  class_col = "ml_class",
                                  edge = c("skip", "pad"),
                                  class_lookup = NULL) {
  edge <- match.arg(edge)
  patch_size <- as.integer(patch_size)
  points <- tibble::as_tibble(points)
  if (!"image_path" %in% names(points) || all(is.na(points$image_path))) {
    points <- match_images(points, image_root = image_root)
  }
  class_col <- pc_resolve_label_col(points, preferred = class_col, arg = "class_col")
  points <- pc_add_class_ids(points, class_col = class_col, id_col = "class_id", class_lookup = class_lookup)
  pc_require_columns(points, c("image_path", "image_id", "point_id", "x_px", "y_px", class_col), "points")

  if (!"split" %in% names(points)) {
    points$split <- NA_character_
  }

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  half <- patch_size %/% 2L
  empty_manifest <- tibble::tibble(
    patch_path = character(), image_path = character(), image_id = character(),
    point_id = integer(), x_px = integer(), y_px = integer(), label = character(),
    class_id = integer(), split = character(), patch_size = integer()
  )

  valid <- points[!is.na(points$image_path), , drop = FALSE]
  image_groups <- split(valid, valid$image_path)
  n_skipped <- 0L

  manifest <- purrr::imap_dfr(image_groups, function(df, image_path) {
    if (!file.exists(image_path)) {
      cli::cli_warn("Skipping patches for missing image {.file {image_path}}.")
      return(empty_manifest)
    }

    img <- magick::image_read(image_path)
    info <- magick::image_info(img)
    width <- as.integer(info$width[1])
    height <- as.integer(info$height[1])

    pad <- 0L
    if (edge == "pad") {
      # Pad once per image, not once per point.
      pad <- patch_size
      img <- magick::image_border(img, color = "black", geometry = sprintf("%dx%d", pad, pad))
    }

    rows <- purrr::map(seq_len(nrow(df)), function(i) {
      row <- df[i, , drop = FALSE]
      x <- as.integer(row$x_px)
      y <- as.integer(row$y_px)
      label <- as.character(row[[class_col]])
      split <- pc_or(as.character(row$split), "unsplit")

      if (is.na(x) || is.na(y) || is.na(label) || label == "") {
        return(NULL)
      }

      crop_x <- x - half
      crop_y <- y - half
      if (edge == "skip" && (crop_x < 0L || crop_y < 0L ||
        crop_x + patch_size > width || crop_y + patch_size > height)) {
        n_skipped <<- n_skipped + 1L
        return(NULL)
      }

      patch_dir <- file.path(out_dir, pc_safe_slug(split), pc_safe_slug(label))
      dir.create(patch_dir, recursive = TRUE, showWarnings = FALSE)
      patch_file <- file.path(
        patch_dir,
        sprintf(
          "%s_point_%s_%s.jpg",
          pc_safe_slug(row$image_id),
          pc_safe_slug(row$point_id),
          pc_safe_slug(label)
        )
      )
      patch_file <- pc_make_unique_file(patch_file)

      patch <- magick::image_crop(
        img,
        geometry = sprintf("%dx%d+%d+%d", patch_size, patch_size, crop_x + pad, crop_y + pad)
      )
      magick::image_write(patch, path = patch_file, format = "jpeg", quality = 95)

      tibble::tibble(
        patch_path = pc_normalize_path(patch_file, must_work = TRUE),
        image_path = pc_normalize_path(image_path, must_work = TRUE),
        image_id = as.character(row$image_id),
        point_id = as.integer(row$point_id),
        x_px = x,
        y_px = y,
        label = label,
        class_id = as.integer(row$class_id),
        split = split,
        patch_size = patch_size
      )
    })
    dplyr::bind_rows(empty_manifest, purrr::compact(rows))
  })

  if (n_skipped > 0L) {
    cli::cli_inform("Skipped {n_skipped} point{?s} closer than {half} px to an image edge ({.code edge = \"skip\"}).")
  }

  manifest <- dplyr::bind_rows(empty_manifest, manifest)
  manifest_path <- file.path(out_dir, "patch_manifest.csv")
  readr::write_csv(manifest, manifest_path)
  manifest
}

#' Write ML point CSV files
#'
#' Writes `labels.csv`, `class_lookup.csv`, and split-specific label CSVs when a
#' `split` column is present.
#'
#' @param points An ML-ready point table or tidy point table.
#' @param out_dir Output directory.
#' @param class_lookup Optional fixed class lookup to write instead of one
#'   derived from `points`.
#'
#' @return A named list of written file paths.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' ml <- make_ml_points(read_cpce_file(cpc), class_col = "raw_label")
#' write_ml_points_csv(ml, file.path(tempdir(), "pointcoral-ml-csv-example"))
write_ml_points_csv <- function(points, out_dir, class_lookup = NULL) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  points <- tibble::as_tibble(points)

  labels_path <- file.path(out_dir, "labels.csv")
  readr::write_csv(points, labels_path)
  paths <- list(labels = labels_path)

  lookup <- if (!is.null(class_lookup)) {
    pc_read_class_lookup(class_lookup)
  } else {
    class_col <- if ("label" %in% names(points)) "label" else "ml_class"
    make_class_lookup(points, class_col = class_col, id_col = "class_id")
  }
  lookup_path <- file.path(out_dir, "class_lookup.csv")
  readr::write_csv(lookup, lookup_path)
  paths$class_lookup <- lookup_path

  if ("split" %in% names(points)) {
    for (split_name in c("train", "val", "test")) {
      split_points <- points |>
        dplyr::filter(.data$split == split_name)
      split_path <- file.path(out_dir, paste0("labels_", split_name, ".csv"))
      readr::write_csv(split_points, split_path)
      paths[[paste0("labels_", split_name)]] <- split_path
    }
  }

  paths
}

#' Create sparse semantic segmentation masks from point labels
#'
#' Writes 8-bit PNG masks where pixels near each point contain that point's
#' `class_id` and all other pixels are `ignore_index`. These are weak labels,
#' not dense human-annotated segmentation masks.
#'
#' Each pixel within `radius` of one or more points takes the class of the
#' nearest point, so the mask does not depend on row order. The manifest
#' records `n_conflict_pixels`, the number of pixels within reach of points
#' with different classes; a large value means `radius` is too big for the
#' point spacing.
#'
#' @param points A tidy point table.
#' @param image_root Image root used to match images when needed.
#' @param out_dir Output directory.
#' @param radius Disk radius in pixels around each point.
#' @param ignore_index Pixel value for unlabeled pixels (0 to 255). It must not
#'   equal any class ID.
#' @param background_index Optional value reserved for a background class in
#'   downstream schemas. Sparse masks never write it; when supplied it is
#'   checked against class IDs and recorded in the manifest. The default
#'   `NULL` reserves nothing, because class IDs from crosswalks usually start at
#'   0.
#' @param class_col Label column used to assign `class_id` values when they are
#'   missing. Defaults to `ml_class`, with automatic fallback to raw CPCe labels
#'   for bare workflows without a crosswalk.
#' @param class_lookup Optional fixed class lookup; see [make_ml_points()].
#'
#' @return A mask manifest tibble.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
#' out_dir <- file.path(tempdir(), "pointcoral-masks-example")
#' make_sparse_masks(
#'   pts[1:3, ],
#'   image_root = example_dir,
#'   out_dir = out_dir,
#'   radius = 2,
#'   class_col = "raw_label"
#' )
make_sparse_masks <- function(points,
                              image_root,
                              out_dir,
                              radius = 3,
                              ignore_index = 255,
                              background_index = NULL,
                              class_col = "ml_class",
                              class_lookup = NULL) {
  points <- tibble::as_tibble(points)
  if (!"image_path" %in% names(points) || all(is.na(points$image_path))) {
    points <- match_images(points, image_root = image_root)
  }
  class_col <- pc_resolve_label_col(points, preferred = class_col, arg = "class_col")
  points <- pc_add_class_ids(points, class_col = class_col, id_col = "class_id", class_lookup = class_lookup)
  pc_require_columns(points, c("image_path", "image_id", "x_px", "y_px", "class_id"), "points")

  ignore_index <- as.integer(ignore_index)
  if (length(ignore_index) != 1L || is.na(ignore_index) || ignore_index < 0L || ignore_index > 255L) {
    cli::cli_abort("{.arg ignore_index} must be a single integer from 0 to 255.")
  }
  ids <- sort(unique(stats::na.omit(points$class_id)))
  bad_ids <- ids[ids < 0L | ids > 255L]
  if (length(bad_ids) > 0L) {
    cli::cli_abort("8-bit PNG masks need class IDs from 0 to 255; found {.val {bad_ids}}.")
  }
  if (ignore_index %in% ids) {
    cli::cli_abort(c(
      "{.arg ignore_index} ({ignore_index}) is also a class ID.",
      "i" = "Choose another {.arg ignore_index} or renumber the classes."
    ))
  }
  if (!is.null(background_index)) {
    background_index <- as.integer(background_index)
    if (background_index %in% ids) {
      cli::cli_abort(c(
        "{.arg background_index} ({background_index}) is also a class ID.",
        "i" = "Use {.code background_index = NULL} (sparse masks have no background) or renumber the classes."
      ))
    }
  }

  mask_dir <- file.path(out_dir, "masks")
  dir.create(mask_dir, recursive = TRUE, showWarnings = FALSE)

  valid_points <- points |>
    dplyr::filter(!is.na(.data$image_path), !is.na(.data$class_id))

  manifest <- valid_points |>
    split(valid_points$image_path) |>
    purrr::imap_dfr(function(df, image_path) {
      info <- pc_get_image_info(image_path)
      if (!isTRUE(info$image_ok[1])) {
        cli::cli_warn("Skipping sparse mask for {.file {image_path}}: {info$image_error[1]}")
        return(tibble::tibble())
      }

      mask <- matrix(
        ignore_index,
        nrow = info$image_height[1],
        ncol = info$image_width[1]
      )
      painted <- pc_paint_disks(
        mask,
        x0 = as.integer(df$x_px),
        y0 = as.integer(df$y_px),
        class_id = df$class_id,
        radius = radius
      )

      mask_file <- file.path(mask_dir, paste0(pc_safe_slug(df$image_id[1]), "_mask.png"))
      mask_file <- pc_make_unique_file(mask_file)
      pc_write_png_mask(painted$mask, mask_file)

      tibble::tibble(
        image_path = pc_normalize_path(image_path, must_work = TRUE),
        image_id = as.character(df$image_id[1]),
        mask_path = pc_normalize_path(mask_file, must_work = TRUE),
        image_width = info$image_width[1],
        image_height = info$image_height[1],
        n_points = nrow(df),
        n_conflict_pixels = painted$n_conflict_pixels,
        radius = radius,
        ignore_index = ignore_index,
        background_index = if (is.null(background_index)) NA_integer_ else background_index,
        split = if ("split" %in% names(df)) as.character(df$split[1]) else NA_character_
      )
    })

  manifest_path <- file.path(out_dir, "manifest.csv")
  readr::write_csv(manifest, manifest_path)
  manifest
}

#' Export point labels in CoralNet's annotation CSV format
#'
#' Writes a CSV with CoralNet's annotation-upload columns `Name`, `Row`,
#' `Column`, and `Label`. Rows and columns are 0-based pixel positions in the
#' image, matching CoralNet. This helper only writes a local file; it does not
#' connect to CoralNet. Every label must exist (as a short code) in the
#' CoralNet source's labelset, so `class_col` usually should be `"raw_code"`.
#'
#' @param points A tidy point table.
#' @param out_dir Output directory.
#' @param class_col Label column written to `Label`. Defaults to the raw CPCe
#'   code.
#'
#' @return Path to the written CSV.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' export_coralnet_points(
#'   read_cpce_file(cpc),
#'   file.path(tempdir(), "pointcoral-coralnet-example")
#' )
export_coralnet_points <- function(points, out_dir, class_col = "raw_code") {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  points <- tibble::as_tibble(points)
  class_col <- pc_resolve_label_col(points, preferred = class_col, arg = "class_col")
  pc_require_columns(points, c("x_px", "y_px"), "points")

  name <- if (pc_col_has_values(points, "image_file")) {
    basename(as.character(points$image_file))
  } else {
    basename(as.character(points$image_path))
  }

  out <- tibble::tibble(
    Name = name,
    Row = as.integer(points$y_px),
    Column = as.integer(points$x_px),
    Label = as.character(points[[class_col]])
  )
  dropped <- is.na(out$Name) | is.na(out$Row) | is.na(out$Column) | is.na(out$Label) | out$Label == ""
  if (any(dropped)) {
    cli::cli_warn("Dropped {sum(dropped)} point{?s} without an image name, pixel position, or label.")
    out <- out[!dropped, , drop = FALSE]
  }

  path <- file.path(out_dir, "coralnet_points.csv")
  readr::write_csv(out, path)
  path
}

#' Export YOLO-style classification patches
#'
#' Extracts point-centered patches into split/class folders and writes a patch
#' manifest.
#'
#' @param points A tidy point table.
#' @param image_root Image root.
#' @param out_dir Output directory.
#' @param patch_size Patch size in pixels.
#' @param class_col Class column used for folder names.
#' @param class_lookup Optional fixed class lookup; see [make_ml_points()].
#'
#' @return A patch manifest tibble.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
#' export_yolo_classification(
#'   pts[20:25, ],
#'   image_root = example_dir,
#'   out_dir = file.path(tempdir(), "pointcoral-yolo-example"),
#'   patch_size = 64
#' )
export_yolo_classification <- function(points,
                                       image_root,
                                       out_dir,
                                       patch_size = 224,
                                       class_col = "ml_class",
                                       class_lookup = NULL) {
  extract_point_patches(
    points = points,
    image_root = image_root,
    out_dir = out_dir,
    patch_size = patch_size,
    class_col = class_col,
    edge = "skip",
    class_lookup = class_lookup
  )
}

#' Export SegFormer-style sparse masks
#'
#' Writes sparse weak-label masks and a manifest. These are not dense
#' segmentation annotations.
#'
#' @param points A tidy point table.
#' @param image_root Image root.
#' @param out_dir Output directory.
#' @param radius Point disk radius.
#' @param class_col Label column used for class IDs.
#' @param class_lookup Optional fixed class lookup; see [make_ml_points()].
#'
#' @return A mask manifest tibble.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
#' export_segformer_sparse(
#'   pts[1:3, ],
#'   image_root = example_dir,
#'   out_dir = file.path(tempdir(), "pointcoral-segformer-example"),
#'   radius = 2
#' )
export_segformer_sparse <- function(points,
                                    image_root,
                                    out_dir,
                                    radius = 3,
                                    class_col = "ml_class",
                                    class_lookup = NULL) {
  make_sparse_masks(
    points = points,
    image_root = image_root,
    out_dir = out_dir,
    radius = radius,
    class_col = class_col,
    class_lookup = class_lookup
  )
}
