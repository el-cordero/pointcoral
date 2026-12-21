extdata <- function() system.file("extdata", package = "pointcoral")

test_points_clean <- function() {
  pts <- read_cpce_folder(extdata(), image_root = extdata(), recursive = FALSE)
  xwalk <- read_label_crosswalk(file.path(extdata(), "pointcoral_example_crosswalk.csv"))
  standardize_labels(pts, xwalk)
}

test_that("image summaries sum to 100 and include zero-cover classes", {
  pts <- test_points_clean()
  expect_equal(pts$raw_label[pts$raw_code == "PEFL"][1], "PEFL")
  expect_equal(pts$full_label[pts$raw_code == "PEFL"][1], "Peyssonnelia flavescens")
  expect_equal(pts$major_category[pts$raw_code == "PEFL"][1], "PEYSSONNELIACEAE")

  image_summary <- summarize_images(pts, class_col = "major_category")

  totals <- image_summary |>
    dplyr::group_by(image_id) |>
    dplyr::summarise(total = sum(percent), rows = dplyr::n(), .groups = "drop")

  expect_equal(nrow(totals), 2)
  expect_true(all(abs(totals$total - 100) < 1e-8))
  # Every class appears for every image (zeros included).
  expect_equal(length(unique(totals$rows)), 1)
  raw_summary <- summarize_images(pts, class_col = "raw_label")
  expect_true(any(raw_summary$n == 0))
  expect_equal(
    nrow(raw_summary),
    length(unique(pts$image_id)) * length(unique(pts$raw_label))
  )
})

test_that("excluded classes leave both numerator and denominator", {
  pts <- test_points_clean()
  first <- pts$image_id == pts$image_id[1]
  idx <- which(first)[1:10]
  pts$raw_code[idx] <- "SHAD"
  xwalk <- read_label_crosswalk(file.path(extdata(), "pointcoral_example_crosswalk.csv"))
  pts <- standardize_labels(pts, xwalk)

  s <- summarize_images(pts, class_col = "major_category")
  one <- s[s$image_id == pts$image_id[1], ]
  expect_equal(unique(one$n_points), 90L)
  expect_equal(unique(one$n_excluded), 10L)
  expect_false("TAPE, WAND, SHADOW (TWS)" %in% one$major_category)
  expect_equal(sum(one$percent), 100)

  s_all <- summarize_images(pts, class_col = "major_category", use_include = FALSE)
  expect_equal(unique(s_all$n_points[s_all$image_id == pts$image_id[1]]), 100L)

  s_ex <- summarize_images(pts, class_col = "major_category", exclude = "SPONGES (S)")
  expect_false("SPONGES (S)" %in% s_ex$major_category)
  expect_true(all(abs(tapply(s_ex$percent, s_ex$image_id, sum) - 100) < 1e-8))
})

test_that("transect and site summaries average images with SE", {
  pts <- test_points_clean()
  pts <- add_image_metadata(pts, metadata = data.frame(
    image_id = unique(pts$image_id), site = "Reef", transect = "T1"
  ))

  img <- summarize_images(pts, class_col = "major_category")
  tr <- summarize_transects(pts, class_col = "major_category")

  expect_true(all(c("percent", "sd_percent", "se_percent", "n_units", "percent_pooled") %in% names(tr)))
  expect_equal(unique(tr$n_units), 2L)
  expect_equal(sum(tr$percent), 100)

  sponge <- "SPONGES (S)"
  expect_equal(
    tr$percent[tr$major_category == sponge],
    mean(img$percent[img$major_category == sponge])
  )
  expect_equal(
    tr$se_percent[tr$major_category == sponge],
    stats::sd(img$percent[img$major_category == sponge]) / sqrt(2)
  )

  site <- summarize_sites(pts, class_col = "major_category")
  expect_equal(site$percent, tr$percent)

  pooled <- summarize_points(pts, by = "transect", class_col = "major_category", unit = NULL)
  expect_false("se_percent" %in% names(pooled))
  expect_equal(
    pooled$percent[pooled$major_category == sponge],
    tr$percent_pooled[tr$major_category == sponge]
  )

  expect_warning(summarize_transects(test_points_clean(), class_col = "major_category"), "transect")
})

test_that("bare CPCe workflow works without a crosswalk", {
  pts <- read_cpce_folder(extdata(), image_root = extdata(), recursive = FALSE)

  expect_true(all(!is.na(pts$raw_label)))
  expect_true(all(is.na(pts$major_category)))

  image_summary <- summarize_images(pts)
  expect_true("raw_label" %in% names(image_summary))

  totals <- image_summary |>
    dplyr::group_by(image_id) |>
    dplyr::summarise(total = sum(percent), .groups = "drop")
  expect_true(all(abs(totals$total - 100) < 1e-8))

  split <- suppressWarnings(
    split_ml_points(pts, split_by = "image", train = 0.5, val = 0, test = 0.5, seed = 10)
  )
  ml <- make_ml_points(split)
  expect_setequal(sort(unique(ml$label)), sort(unique(pts$raw_label)))
  expect_true(all(!is.na(ml$class_id)))

  out_dir <- tempfile("bare-pointcoral-")
  result <- suppressWarnings(run_pointcoral(
    cpce_dir = extdata(),
    image_root = extdata(),
    out_dir = out_dir,
    recursive = FALSE,
    make_patches = FALSE,
    make_masks = TRUE,
    make_qc = FALSE,
    split_by = "image",
    train = 0.5, val = 0, test = 0.5
  ))

  expect_equal(result$class_col, "raw_label")
  expect_equal(nrow(result$crosswalk_check), 0)
  expect_true(file.exists(result$paths$points_clean))
  expect_true(file.exists(result$paths$labels))
  expect_true(file.exists(result$paths$split_check))
  expect_true(nrow(result$mask_manifest) > 0)
  expect_true(all(!is.na(result$points_clean$class_id)))
  written_lookup <- readr::read_csv(result$paths$class_lookup, show_col_types = FALSE)
  expect_equal(written_lookup$class_id, result$class_lookup$class_id)
})

test_that("splits keep units together, check coverage, and refuse empty structure", {
  pts <- test_points_clean()
  split <- suppressWarnings(
    split_ml_points(pts, split_by = "image", train = 0.5, val = 0, test = 0.5, seed = 10)
  )

  leakage <- split |>
    dplyr::distinct(image_id, split) |>
    dplyr::count(image_id) |>
    dplyr::filter(n > 1)

  expect_equal(nrow(leakage), 0)
  expect_setequal(sort(unique(split$split)), c("test", "train"))
  expect_s3_class(attr(split, "split_check"), "data.frame")

  # Raw labels differ between the two images, so one image cannot hold them all.
  expect_warning(
    split_ml_points(pts, split_by = "image", train = 0.5, val = 0, test = 0.5, seed = 10, class_col = "raw_label"),
    "absent from"
  )
  expect_warning(
    split_ml_points(pts, split_by = "image", train = 0.7, val = 0.15, test = 0.15),
    "received"
  )
  expect_error(split_ml_points(pts, split_by = "transect"), "transect")

  # The caller's random-number stream is not disturbed.
  set.seed(42)
  expected <- stats::runif(1)
  set.seed(42)
  suppressWarnings(split_ml_points(pts, split_by = "image", train = 0.5, val = 0, test = 0.5, seed = 7))
  expect_equal(stats::runif(1), expected)
})

test_that("class IDs are stable and can be fixed with a lookup", {
  pts <- test_points_clean()
  all_ids <- make_class_lookup(pts, "ml_class")

  # Excluding a class from ML must not renumber the others.
  pts$include_in_ml[pts$ml_class == "SPONGES (S)"] <- FALSE
  ml <- suppressMessages(make_ml_points(pts, class_col = "ml_class"))
  expect_false("SPONGES (S)" %in% ml$label)
  expect_equal(
    unique(ml$class_id[ml$label == "CORALLINE ALGAE (CA)"]),
    all_ids$class_id[all_ids$label == "CORALLINE ALGAE (CA)"]
  )

  bare <- read_cpce_folder(extdata(), image_root = extdata(), recursive = FALSE)
  lookup <- data.frame(label = rev(sort(unique(bare$raw_label))))
  lookup$class_id <- seq_len(nrow(lookup)) + 10L
  fixed <- make_ml_points(bare, class_col = "raw_label", class_lookup = lookup)
  expect_equal(
    fixed$class_id,
    lookup$class_id[match(fixed$label, lookup$label)]
  )

  short <- lookup[-1, ]
  expect_error(make_ml_points(bare, class_col = "raw_label", class_lookup = short), "missing from")
  dup <- rbind(lookup, data.frame(label = "extra", class_id = lookup$class_id[1]))
  expect_error(make_ml_points(bare, class_col = "raw_label", class_lookup = dup), "more than one label")
})

test_that("patches are centred on the 0-based pixel", {
  pts <- test_points_clean()
  pts <- suppressWarnings(split_ml_points(pts, split_by = "image", train = 1, val = 0, test = 0, seed = 1))
  small <- pts[pts$image_id == pts$image_id[1], ][1:3, ]
  small$x_px[1] <- 0L
  small$y_px[1] <- 0L
  out_dir <- tempfile("patches-")

  manifest <- extract_point_patches(
    small,
    image_root = extdata(),
    out_dir = out_dir,
    patch_size = 33,
    edge = "pad"
  )

  expect_equal(nrow(manifest), 3)
  expect_true(all(file.exists(manifest$patch_path)))
  info <- magick::image_info(magick::image_read(manifest$patch_path[1]))
  expect_equal(info$width[1], 33)
  expect_equal(info$height[1], 33)

  # The written patch matches a crop whose centre is pixel (x_px, y_px) better
  # than crops shifted by one pixel (the 0.1.0 off-by-one).
  img <- magick::image_read(small$image_path[2])
  x <- small$x_px[2]
  y <- small$y_px[2]
  written <- as.integer(magick::image_data(magick::image_read(manifest$patch_path[2]), "rgb"))
  crop_err <- function(dx, dy) {
    ref <- magick::image_crop(
      magick::image_border(img, "black", "33x33"),
      sprintf("33x33+%d+%d", x - 16L + 33L + dx, y - 16L + 33L + dy)
    )
    mean(abs(written - as.integer(magick::image_data(ref, "rgb"))))
  }
  centred <- crop_err(0, 0)
  expect_lt(centred, crop_err(1, 0))
  expect_lt(centred, crop_err(-1, 0))
  expect_lt(centred, crop_err(0, 1))
  expect_lt(centred, crop_err(0, -1))

  # Corner point: the top-left 16 x 16 block of the padded patch is black.
  corner <- as.integer(magick::image_data(magick::image_read(manifest$patch_path[1]), "rgb"))
  expect_true(max(corner[1:12, 1:12, ]) < 20)

  skipped <- suppressMessages(extract_point_patches(
    small,
    image_root = extdata(),
    out_dir = tempfile("patches-skip-"),
    patch_size = 33,
    edge = "skip"
  ))
  interior <- with(small, x_px - 16L >= 0 & y_px - 16L >= 0 &
    x_px - 16L + 33L <= image_width & y_px - 16L + 33L <= image_height)
  expect_equal(nrow(skipped), sum(interior))
})

test_that("sparse masks follow the pixel convention and ID rules", {
  pts <- test_points_clean()
  small <- pts[pts$image_id == pts$image_id[1], ][1:3, ]
  out_dir <- tempfile("masks-")

  manifest <- make_sparse_masks(
    small,
    image_root = extdata(),
    out_dir = out_dir,
    radius = 2
  )

  expect_equal(nrow(manifest), 1)
  expect_true(file.exists(manifest$mask_path[1]))
  expect_true(is.na(manifest$background_index[1]))

  mask <- pointcoral:::pc_read_png_mask(manifest$mask_path[1])
  expect_equal(nrow(mask), manifest$image_height[1])
  expect_equal(ncol(mask), manifest$image_width[1])
  expect_true(255L %in% mask)
  for (i in seq_len(nrow(small))) {
    expect_equal(mask[small$y_px[i] + 1L, small$x_px[i] + 1L], small$class_id[i])
  }

  # Row order does not matter.
  shuffled <- make_sparse_masks(
    small[3:1, ],
    image_root = extdata(),
    out_dir = tempfile("masks-shuffled-"),
    radius = 2
  )
  expect_identical(pointcoral:::pc_read_png_mask(shuffled$mask_path[1]), mask)

  expect_error(
    make_sparse_masks(small, image_root = extdata(), out_dir = tempfile(), background_index = small$class_id[1]),
    "background_index"
  )
  coral_id <- small$class_id[1]
  expect_error(
    make_sparse_masks(small, image_root = extdata(), out_dir = tempfile(), ignore_index = coral_id),
    "ignore_index"
  )
  big <- small
  big$class_id <- 300L
  expect_error(
    make_sparse_masks(
      big, image_root = extdata(), out_dir = tempfile(),
      class_lookup = data.frame(label = unique(big$ml_class), class_id = 300L + seq_along(unique(big$ml_class)))
    ),
    "0 to 255"
  )

  # Two nearby points with different classes are reported as conflicts.
  near <- small[1:2, ]
  near$x_px <- c(100L, 102L)
  near$y_px <- c(100L, 100L)
  near$ml_class <- c("CORAL (C)", "SPONGES (S)")
  near$class_id <- c(0L, 2L)
  m <- make_sparse_masks(near, image_root = extdata(), out_dir = tempfile(), radius = 3)
  expect_gt(m$n_conflict_pixels, 0)
})

test_that("validation reports missing labels and bad coordinates", {
  pts <- test_points_clean()
  bad <- pts
  bad$raw_label[1] <- NA_character_
  bad$x_px[2] <- bad$image_width[2]

  report <- validate_points(bad)

  expect_true("missing_raw_labels" %in% report$check)
  expect_true("coordinates_outside_image" %in% report$check)
  expect_true("missing_transect" %in% report$check)

  ok <- pts
  ok$x_px[2] <- ok$image_width[2] - 1L
  expect_false("coordinates_outside_image" %in% validate_points(ok)$check)

  skewed <- pts
  skewed$cpce_width <- skewed$cpce_width * 1.2
  expect_true("aspect_ratio_mismatch" %in% validate_points(skewed)$check)
})

test_that("CoralNet export uses CoralNet's column names and 0-based positions", {
  pts <- read_cpce_file(file.path(extdata(), "HIW_158_W_U-1.cpc"))
  path <- export_coralnet_points(pts, tempfile("coralnet-"))
  out <- readr::read_csv(path, show_col_types = FALSE)

  expect_equal(names(out), c("Name", "Row", "Column", "Label"))
  expect_equal(unique(out$Name), "HIW_158_W_U-1.jpg")
  expect_equal(out$Row, pts$y_px)
  expect_equal(out$Column, pts$x_px)
  expect_equal(out$Label, pts$raw_code)
})

test_that("QC overlays are written", {
  pts <- test_points_clean()
  small <- pts[1:3, ]
  out_dir <- tempfile("qc-")

  manifest <- write_qc_overlays(
    small,
    image_root = extdata(),
    out_dir = out_dir
  )

  expect_equal(nrow(manifest), 1)
  expect_true(file.exists(manifest$overlay_path[1]))
})
