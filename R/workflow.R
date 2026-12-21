#' Write a complete pointcoral dataset from imported points
#'
#' Runs the common local workflow: optional metadata, crosswalk
#' standardization, validation, ecological summaries, train/validation/test
#' splits, ML label CSVs, optional point patches, optional sparse masks, and
#' optional QC overlays. If `crosswalk` is `NULL`, the workflow uses the raw
#' CPCe labels already stored in the point table. A crosswalk is an optional
#' standardization layer for full labels, ecological major classes, and custom
#' ML classes.
#'
#' The output folder is marked with a `.pointcoral_output` file so that
#' [read_cpce_folder()] never re-imports it, even when it sits inside the CPCe
#' folder. Class IDs are fixed once, before splitting, and the same lookup is
#' used for labels, patches, and masks; it is written to `ml/class_lookup.csv`.
#'
#' @param points Imported point data.
#' @param image_root Image root for matching images.
#' @param out_dir Output directory.
#' @param crosswalk Optional crosswalk data frame or path.
#' @param patch_size Patch size for point-centered patches.
#' @param make_patches,make_masks,make_qc Whether to write optional outputs.
#' @param class_col Class column to use for ML labels.
#' @param metadata Optional metadata table or path passed to
#'   [add_image_metadata()].
#' @param split_by Split level passed to [split_ml_points()]. The default,
#'   `NULL`, uses `"transect"` when transects are recorded and otherwise
#'   `"image"` with a warning about leakage between overlapping images.
#' @param train,val,test,seed Split proportions and seed.
#' @param class_lookup Optional fixed class lookup (data frame or CSV path with
#'   `label` and `class_id`).
#' @param exclude_classes Optional class labels to drop from percent-cover
#'   denominators; see [summarize_points()].
#'
#' @return A list containing paths, tibbles, and manifests.
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' pts <- read_cpce_folder(example_dir, image_root = example_dir, recursive = FALSE)
#' write_pointcoral_dataset(
#'   points = pts,
#'   image_root = example_dir,
#'   out_dir = file.path(tempdir(), "pointcoral-dataset-example"),
#'   make_patches = FALSE,
#'   make_masks = FALSE,
#'   make_qc = FALSE,
#'   class_col = "raw_label",
#'   split_by = "image",
#'   train = 0.5, val = 0, test = 0.5
#' )
write_pointcoral_dataset <- function(points,
                                     image_root,
                                     out_dir,
                                     crosswalk = NULL,
                                     patch_size = 224,
                                     make_patches = TRUE,
                                     make_masks = FALSE,
                                     make_qc = TRUE,
                                     class_col = "ml_class",
                                     metadata = NULL,
                                     split_by = NULL,
                                     train = 0.7,
                                     val = 0.15,
                                     test = 0.15,
                                     seed = 1,
                                     class_lookup = NULL,
                                     exclude_classes = NULL) {
  points_raw <- tibble::as_tibble(points)
  if (!is.null(metadata)) {
    points_raw <- add_image_metadata(points_raw, metadata = metadata)
  }

  tables_dir <- file.path(out_dir, "tables")
  ml_dir <- file.path(out_dir, "ml")
  patches_dir <- file.path(out_dir, "patches")
  masks_dir <- file.path(out_dir, "sparse_masks")
  qc_dir <- file.path(out_dir, "qc")

  pc_mark_output_dir(out_dir)
  for (dir in c(tables_dir, ml_dir, patches_dir, masks_dir, qc_dir)) {
    dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  }

  points_raw_path <- file.path(tables_dir, "points_raw.csv")
  readr::write_csv(points_raw, points_raw_path)

  crosswalk_report <- tibble::tibble()
  points_clean <- points_raw

  if (!is.null(crosswalk)) {
    crosswalk_tbl <- if (is.character(crosswalk) && length(crosswalk) == 1L) {
      read_label_crosswalk(crosswalk)
    } else {
      tibble::as_tibble(crosswalk)
    }

    crosswalk_report <- check_crosswalk(points_raw, crosswalk_tbl)
    points_clean <- standardize_labels(points_raw, crosswalk_tbl, unknown_action = "warn")
  }

  effective_class_col <- pc_resolve_label_col(
    points_clean,
    preferred = class_col,
    arg = "class_col",
    inform = TRUE
  )

  # Fix class IDs once, on all points, so every export shares one mapping.
  lookup <- if (!is.null(class_lookup)) {
    pc_read_class_lookup(class_lookup)
  } else {
    make_class_lookup(points_clean, class_col = effective_class_col, id_col = "class_id")
  }
  points_clean <- pc_add_class_ids(points_clean, class_col = effective_class_col, class_lookup = lookup)

  points_clean_path <- file.path(tables_dir, "points_clean.csv")
  readr::write_csv(points_clean, points_clean_path)

  crosswalk_check_path <- file.path(tables_dir, "crosswalk_check.csv")
  readr::write_csv(crosswalk_report, crosswalk_check_path)

  validation_report <- validate_points(points_clean)
  validation_path <- file.path(tables_dir, "validation_report.csv")
  readr::write_csv(validation_report, validation_path)

  summary_paths <- write_summary_tables(
    points_clean,
    out_dir = tables_dir,
    class_cols = c("major_category", "clean_label", effective_class_col),
    exclude = exclude_classes
  )

  if (is.null(split_by)) {
    split_by <- if (pc_col_has_values(points_clean, "transect")) "transect" else "image"
    if (identical(split_by, "image")) {
      cli::cli_warn(c(
        "No transects recorded, so splits are made by image.",
        "i" = "Overlapping photoquadrats from one transect can then appear in both training and test data.",
        "i" = "Add transects with {.arg metadata} or {.fn add_image_metadata} for transect-level splits."
      ))
    }
  }

  split_points <- split_ml_points(
    points_clean,
    split_by = split_by,
    train = train,
    val = val,
    test = test,
    seed = seed,
    class_col = effective_class_col
  )
  split_check <- attr(split_points, "split_check")
  ml_points <- make_ml_points(split_points, image_root = image_root, class_col = effective_class_col, class_lookup = lookup)
  ml_paths <- write_ml_points_csv(ml_points, ml_dir, class_lookup = lookup)
  if (!is.null(split_check)) {
    split_check_path <- file.path(ml_dir, "split_check.csv")
    readr::write_csv(split_check, split_check_path)
    ml_paths$split_check <- split_check_path
  }

  patch_manifest <- tibble::tibble()
  if (isTRUE(make_patches)) {
    patch_manifest <- extract_point_patches(
      split_points,
      image_root = image_root,
      out_dir = patches_dir,
      patch_size = patch_size,
      class_col = effective_class_col,
      edge = "skip",
      class_lookup = lookup
    )
  }

  mask_manifest <- tibble::tibble()
  if (isTRUE(make_masks)) {
    mask_manifest <- make_sparse_masks(
      split_points,
      image_root = image_root,
      out_dir = masks_dir,
      class_col = effective_class_col,
      class_lookup = lookup
    )
  }

  label_summary <- qc_label_summary(points_clean, label_col = effective_class_col)
  label_summary_path <- file.path(qc_dir, "label_summary.csv")
  readr::write_csv(label_summary, label_summary_path)

  qc_manifest <- tibble::tibble()
  if (isTRUE(make_qc)) {
    qc_manifest <- write_qc_overlays(
      split_points,
      image_root = image_root,
      out_dir = qc_dir,
      label_col = effective_class_col
    )
  }

  list(
    paths = c(
      list(
        points_raw = points_raw_path,
        points_clean = points_clean_path,
        validation_report = validation_path,
        crosswalk_check = crosswalk_check_path,
        label_summary = label_summary_path
      ),
      summary_paths,
      ml_paths
    ),
    points_raw = points_raw,
    points_clean = points_clean,
    validation_report = validation_report,
    crosswalk_check = crosswalk_report,
    class_col = effective_class_col,
    class_lookup = lookup,
    split_by = split_by,
    ml_points = ml_points,
    patch_manifest = patch_manifest,
    mask_manifest = mask_manifest,
    qc_manifest = qc_manifest,
    label_summary = label_summary
  )
}

#' Run the full pointcoral workflow from folders
#'
#' Reads CPCe files/exports from a folder, matches images, validates points, and
#' writes analysis/ML-ready outputs. A crosswalk is optional. Without one,
#' `pointcoral` uses the raw labels already stored in the CPCe files. With one,
#' it standardizes those raw labels to full labels, ecological classes, and
#' custom ML classes.
#'
#' @param cpce_dir Folder containing CPCe files or exports.
#' @param image_root Folder containing source images.
#' @param out_dir Output directory.
#' @param crosswalk_path Optional path to a user-supplied label crosswalk.
#' @param recursive Whether to search `cpce_dir` recursively.
#' @param class_col Class column to use for ML labels.
#' @param patch_size Patch size for point-centered patches.
#' @param make_patches,make_masks,make_qc Whether to write optional outputs.
#' @param ... Further arguments passed to [write_pointcoral_dataset()], such as
#'   `metadata`, `split_by`, `class_lookup`, or `exclude_classes`.
#'
#' @return A list from [write_pointcoral_dataset()].
#' @export
#'
#' @examples
#' example_dir <- system.file("extdata", package = "pointcoral")
#' run_pointcoral(
#'   cpce_dir = example_dir,
#'   image_root = example_dir,
#'   out_dir = file.path(tempdir(), "pointcoral-run-example"),
#'   recursive = FALSE,
#'   make_patches = FALSE,
#'   make_masks = FALSE,
#'   make_qc = FALSE,
#'   class_col = "raw_label",
#'   split_by = "image",
#'   train = 0.5, val = 0, test = 0.5
#' )
run_pointcoral <- function(cpce_dir,
                           image_root,
                           out_dir,
                           crosswalk_path = NULL,
                           recursive = TRUE,
                           class_col = "ml_class",
                           patch_size = 224,
                           make_patches = TRUE,
                           make_masks = FALSE,
                           make_qc = TRUE,
                           ...) {
  points <- read_cpce_folder(
    path = cpce_dir,
    image_root = image_root,
    recursive = recursive
  )

  write_pointcoral_dataset(
    points = points,
    image_root = image_root,
    out_dir = out_dir,
    crosswalk = crosswalk_path,
    patch_size = patch_size,
    make_patches = make_patches,
    make_masks = make_masks,
    make_qc = make_qc,
    class_col = class_col,
    ...
  )
}
