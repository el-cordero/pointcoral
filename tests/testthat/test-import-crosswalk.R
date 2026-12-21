example_dir <- function() system.file("extdata", package = "pointcoral")

# Write a small synthetic .cpc next to a copy of a bundled image.
write_test_cpc <- function(dir,
                           roi_fraction = 1,
                           points = data.frame(x = c(0, 22800, 45600), y = c(0, 14340, 28680)),
                           labels = c("SPO", "NA", "S"),
                           names = as.character(seq_len(nrow(points)))) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  file.copy(file.path(example_dir(), "HIW_158_W_U-1.jpg"), file.path(dir, "TEST-1.jpg"))
  w <- 45600
  h <- 28680
  rw <- w * roi_fraction
  rh <- h * roi_fraction
  lines <- c(
    sprintf('"C:\\CODES.TXT","E:\\Survey\\Reef A\\30 meters\\TEST-1.jpg",%d,%d,17307,10889', w, h),
    sprintf("0,%s", rh), sprintf("%s,%s", rw, rh), sprintf("%s,0", rw), "0,0",
    nrow(points),
    sprintf("%s,%s", points$x, points$y),
    sprintf('"%s","%s","Notes",""', names, labels)
  )
  path <- file.path(dir, "TEST-1.cpc")
  writeLines(lines, path)
  path
}

test_that("sample CPCe files are parsed and matched to sibling images", {
  cpc_files <- file.path(example_dir(), c("HIW_158_W_U-1.cpc", "H_211_E_U-1.cpc"))
  pts <- lapply(cpc_files, read_cpce_file)

  expect_equal(nrow(pts[[1]]), 100)
  expect_equal(nrow(pts[[2]]), 100)
  expect_true(all(c("cpce_x", "cpce_y", "x_px", "y_px", "raw_code", "inside_roi") %in% names(pts[[1]])))
  expect_true(file.exists(pts[[1]]$image_path[1]))
  expect_equal(pts[[1]]$image_width[1], 900L)
  expect_equal(pts[[2]]$image_height[1], 570L)

  # Scaling uses the header (45600 x 28680 CPCe units = 3040 x 1912 px x 15).
  expect_equal(unique(pts[[1]]$cpce_scale_by), "header")
  expect_equal(unique(pts[[1]]$cpce_width), 45600)
  expect_equal(unique(pts[[1]]$cpce_height), 28680)

  # 0-based pixel indices stay inside the image.
  for (p in pts) {
    expect_true(all(p$x_px >= 0 & p$x_px < p$image_width))
    expect_true(all(p$y_px >= 0 & p$y_px < p$image_height))
  }

  # Sampling structure is not invented.
  expect_true(all(is.na(pts[[1]]$transect)))
  expect_equal(unique(pts[[1]]$site), "Hole in the Wall")
  expect_equal(unique(pts[[1]]$depth_m), 48)
})

test_that("coordinate conversion uses proportional scaling with 0-based pixels", {
  pts <- tibble::tibble(cpce_x = c(0, 50, 99.99, 100), cpce_y = c(0, 25, 49.99, 50))
  out <- convert_cpce_coords(pts, 100, 50, 1000, 500)

  expect_equal(out$x_px, c(0L, 500L, 999L, 999L))
  expect_equal(out$y_px, c(0L, 250L, 499L, 499L))

  outside <- convert_cpce_coords(tibble::tibble(cpce_x = 120, cpce_y = -5), 100, 50, 1000, 500)
  expect_equal(outside$x_px, 1200L)
  expect_equal(outside$y_px, -50L)
})

test_that("header scaling is correct when the ROI border is smaller than the image", {
  dir <- tempfile("cpc-roi-")
  pts_xy <- data.frame(x = c(0.8 * 45600, 22800), y = c(0.8 * 28680, 14340))
  cpc <- write_test_cpc(dir, roi_fraction = 0.8, points = pts_xy, labels = c("SPO", "S"))

  header <- read_cpce_file(cpc)
  expect_equal(header$x_px[1], 720L) # 80% of a 900 px wide image
  expect_equal(header$y_px[1], 452L) # floor(0.8 * 566)
  expect_equal(header$x_px[2], 450L)

  roi <- read_cpce_file(cpc, scale_by = "roi")
  expect_equal(roi$x_px[1], 899L) # the 0.1.0 behaviour stretched the border to the image edge
  expect_equal(unique(roi$cpce_scale_by), "roi")

  outside <- read_cpce_file(write_test_cpc(
    tempfile("cpc-roi2-"),
    roi_fraction = 0.5,
    points = data.frame(x = c(1000, 40000), y = c(1000, 20000)),
    labels = c("SPO", "S")
  ))
  expect_equal(outside$inside_roi, c(TRUE, FALSE))
  expect_true("points_outside_roi" %in% validate_points(outside)$check)
})

test_that("labels are joined by position and the code 'NA' is kept", {
  dir <- tempfile("cpc-labels-")
  cpc <- write_test_cpc(dir, names = c("A1", "A2", "A3"))
  pts <- read_cpce_file(cpc)

  expect_equal(pts$point_id, 1:3)
  expect_equal(pts$cpce_point_label, c("A1", "A2", "A3"))
  expect_equal(pts$raw_code, c("SPO", "NA", "S"))
  expect_false(anyNA(pts$raw_code))
  expect_equal(unique(pts$site), "Reef A")
  expect_equal(unique(pts$depth_m), 30)
})

test_that("add_image_metadata adds structure from patterns, tables, and functions", {
  pts <- read_cpce_folder(example_dir(), image_root = example_dir(), recursive = FALSE)

  by_pattern <- add_image_metadata(pts, pattern = "^(.*)-([0-9]+)$", fields = c("transect", "frame"))
  expect_setequal(unique(by_pattern$transect), c("HIW_158_W_U", "H_211_E_U"))
  expect_equal(unique(by_pattern$frame), "1")

  meta <- data.frame(
    image_id = c("HIW_158_W_U-1", "H_211_E_U-1"),
    site = c("Site one", "Site two"),
    transect = c("T1", "T1"),
    survey_date = c("2009-06-01", "2009-06-02")
  )
  by_table <- add_image_metadata(by_pattern, metadata = meta)
  expect_equal(unique(by_table$transect), "T1")
  expect_setequal(unique(by_table$site), c("Site one", "Site two"))
  expect_s3_class(by_table$survey_date, "Date")

  by_fn <- add_image_metadata(pts, fn = function(ids) data.frame(reviewer = toupper(substr(ids, 1, 1))))
  expect_equal(unique(by_fn$reviewer), "H")

  expect_warning(
    add_image_metadata(pts, pattern = "^ZZZ(.*)$", fields = "transect"),
    "did not match"
  )
  expect_error(add_image_metadata(pts), "Supply at least one")
  expect_error(
    add_image_metadata(pts, metadata = rbind(meta, meta)),
    "more than one row"
  )
})

test_that("match_images fills image paths and dimensions", {
  pts <- read_cpce_file(file.path(example_dir(), "HIW_158_W_U-1.cpc"))
  expected_x <- pts$x_px
  pts$image_path <- NA_character_
  pts$image_width <- NA_integer_
  pts$image_height <- NA_integer_
  pts$x_px <- NA_integer_

  matched <- match_images(pts, image_root = example_dir())

  expect_true(all(!is.na(matched$image_path)))
  expect_equal(unique(matched$image_width), 900L)
  expect_equal(unique(matched$image_height), 566L)
  expect_equal(matched$x_px, expected_x)
})

test_that("read_cpce_folder never re-imports pointcoral outputs", {
  src <- tempfile("cpce-src-")
  dir.create(src)
  file.copy(list.files(example_dir(), full.names = TRUE), src)

  first <- read_cpce_folder(src, image_root = src)
  expect_equal(nrow(first), 200)

  suppressWarnings(write_pointcoral_dataset(
    first,
    image_root = src,
    out_dir = file.path(src, "outputs_run1"),
    make_patches = FALSE, make_qc = FALSE,
    class_col = "raw_label", split_by = "image", train = 0.5, val = 0, test = 0.5
  ))
  expect_true(file.exists(file.path(src, "outputs_run1", ".pointcoral_output")))

  # A stray copy of an output table outside the marked folder is also skipped.
  file.copy(file.path(src, "outputs_run1", "tables", "points_clean.csv"), src)

  second <- read_cpce_folder(src, image_root = src)
  expect_equal(nrow(second), 200)
  expect_equal(nrow(read_cpce_folder(src, image_root = src, exclude = "HIW_")), 100)
})

test_that("crosswalk reading, checking, and standardization work", {
  pts <- read_cpce_file(file.path(example_dir(), "HIW_158_W_U-1.cpc"))
  xwalk <- read_label_crosswalk(file.path(example_dir(), "pointcoral_example_crosswalk.csv"))

  expect_true(all(c("raw_code", "ml_class", "class_id") %in% names(xwalk)))
  expect_true("NA" %in% xwalk$raw_code)
  expect_equal(xwalk$full_label[xwalk$raw_code == "NA"][1], "Neogoniolithon accretum")
  expect_equal(xwalk$full_label[xwalk$raw_code == "MD"][1], "Madracis decactis")
  expect_equal(xwalk$full_label[xwalk$raw_code == "MM"][1], "Madracis mirabilis")
  expect_equal(xwalk$full_label[xwalk$raw_code == "MF"][1], "Mycetophyllia ferox")
  expect_equal(xwalk$full_label[xwalk$raw_code == "PD"][1], "Porites divaricata")
  expect_equal(xwalk$full_label[xwalk$raw_code == "PF"][1], "Porites furcata")
  expect_false(any(xwalk$include_in_analysis[xwalk$major_category == "TAPE, WAND, SHADOW (TWS)"]))

  report <- check_crosswalk(pts, xwalk)
  expect_false("missing_from_crosswalk" %in% report$issue_type)

  clean <- standardize_labels(pts, xwalk)
  expect_true(all(!is.na(clean$full_label)))
  expect_true(all(!is.na(clean$ml_class)))
  expect_true(all(!is.na(clean$class_id)))
  expect_equal(clean$raw_label[clean$raw_code == "SPO"][1], "SPO")
  expect_equal(clean$full_label[clean$raw_code == "SPO"][1], "Sponge")
  expect_equal(clean$major_category[clean$raw_code == "SPO"][1], "SPONGES (S)")
  expect_equal(clean$ml_class[clean$raw_code == "SPO"][1], "SPONGES (S)")
})

test_that("standardize_labels ignores surrounding whitespace in keys", {
  pts <- read_cpce_file(file.path(example_dir(), "HIW_158_W_U-1.cpc"))
  xwalk <- read_label_crosswalk(file.path(example_dir(), "pointcoral_example_crosswalk.csv"))
  pts$raw_code[1] <- paste0(" ", pts$raw_code[1], "  ")

  clean <- standardize_labels(pts, xwalk, unknown_action = "error")
  expect_false(is.na(clean$ml_class[1]))
  expect_equal(clean$raw_code[1], pts$raw_code[1]) # raw value preserved
  expect_false(any(grepl("^\\.pc_", names(clean))))
})

test_that("CPCe output raw tabs are extracted with image names and major categories", {
  raw_tabs <- read_cpce_output_raw_tabs(
    file.path(example_dir(), "pointcoral_example_cpce_output_raw_tabs.xlsx")
  )

  expect_equal(names(raw_tabs)[1], "image_name")
  expect_equal(names(raw_tabs)[2], "point_index")
  expect_setequal(unique(raw_tabs$image_name), c("Sample_A", "Sample_B"))
  expect_true("cpce_major_category" %in% names(raw_tabs))
  expect_true("major_category" %in% names(raw_tabs))
  expect_false(any(grepl("^deep_cres_", raw_tabs$image_name, ignore.case = TRUE)))
  expect_equal(raw_tabs$point_index[raw_tabs$image_name == "Sample_A"], seq_len(4))
  expect_equal(raw_tabs$point_index[raw_tabs$image_name == "Sample_B"], seq_len(3))

  expect_equal(
    raw_tabs$major_category[raw_tabs$image_name == "Sample_A" & raw_tabs$raw_data == "SPO"],
    "SPONGES (S)"
  )
  expect_equal(
    raw_tabs$major_category[raw_tabs$image_name == "Sample_A" & raw_tabs$raw_data == "PEYS"],
    "PEYSSONNELIACEAE"
  )
  expect_equal(
    raw_tabs$cpce_major_category[raw_tabs$image_name == "Sample_A" & raw_tabs$raw_data == "PEYS"],
    "MA"
  )
})

test_that("check_crosswalk reports unmapped labels", {
  pts <- read_cpce_file(file.path(example_dir(), "HIW_158_W_U-1.cpc"))
  xwalk <- read_label_crosswalk(file.path(example_dir(), "pointcoral_example_crosswalk.csv"))
  xwalk <- xwalk[xwalk$raw_code != "SPO", ]

  report <- check_crosswalk(pts, xwalk)
  expect_true("missing_from_crosswalk" %in% report$issue_type)
  expect_error(standardize_labels(pts, xwalk, unknown_action = "error"))
})

test_that("make_class_lookup is one-to-one and fills gaps after existing IDs", {
  pts <- tibble::tibble(
    ml_class = c("a", "b", "c", "a"),
    clean_label = c("a1", "b1", "c1", "a2"),
    class_id = c(5L, 2L, NA, 5L)
  )

  expect_warning(lookup <- make_class_lookup(pts, "ml_class"), "had no")
  expect_equal(lookup$class_id[lookup$label == "a"], 5L)
  expect_equal(lookup$class_id[lookup$label == "c"], 6L)
  expect_false(anyDuplicated(lookup$class_id) > 0)

  # IDs shared across clean labels belong to ml_class: reassign for clean_label.
  expect_warning(by_clean <- make_class_lookup(pts, "clean_label"), "shared by several")
  expect_equal(by_clean$class_id, 0:3)

  bad <- pts
  bad$class_id[4] <- 9L
  expect_error(make_class_lookup(bad, "ml_class"), "more than one")

  none <- make_class_lookup(pts[c("ml_class")], "ml_class")
  expect_equal(none$class_id, 0:2)
})
