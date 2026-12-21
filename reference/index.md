# Package index

## Import

- [`read_cpce_file()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_file.md)
  :

  Read one CPCe `.cpc` file

- [`read_cpce_folder()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_folder.md)
  : Read CPCe files and exports from a folder

- [`read_cpce_export()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_export.md)
  : Read a CPCe CSV or Excel export

- [`read_cpce_output_raw_tabs()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_output_raw_tabs.md)
  :

  Read `_raw` sheets from a CPCe output workbook

- [`match_images()`](https://el-cordero.github.io/pointcoral/reference/match_images.md)
  : Match CPCe point rows to image files

- [`convert_cpce_coords()`](https://el-cordero.github.io/pointcoral/reference/convert_cpce_coords.md)
  : Convert CPCe coordinates to image pixel coordinates

## Organize

- [`add_image_metadata()`](https://el-cordero.github.io/pointcoral/reference/add_image_metadata.md)
  : Add site, transect, and other image metadata
- [`read_label_crosswalk()`](https://el-cordero.github.io/pointcoral/reference/read_label_crosswalk.md)
  : Read a label crosswalk
- [`check_crosswalk()`](https://el-cordero.github.io/pointcoral/reference/check_crosswalk.md)
  : Check a label crosswalk against point data
- [`standardize_labels()`](https://el-cordero.github.io/pointcoral/reference/standardize_labels.md)
  : Standardize CPCe labels with a crosswalk
- [`make_class_lookup()`](https://el-cordero.github.io/pointcoral/reference/make_class_lookup.md)
  : Make a class lookup table

## Check

- [`validate_points()`](https://el-cordero.github.io/pointcoral/reference/validate_points.md)
  : Validate a point table
- [`qc_label_summary()`](https://el-cordero.github.io/pointcoral/reference/qc_label_summary.md)
  : Summarize point-label QC issues
- [`plot_points_on_image()`](https://el-cordero.github.io/pointcoral/reference/plot_points_on_image.md)
  : Plot CPCe points on an image
- [`write_qc_overlays()`](https://el-cordero.github.io/pointcoral/reference/write_qc_overlays.md)
  : Write QC overlays for point annotations

## Summarize

- [`summarize_points()`](https://el-cordero.github.io/pointcoral/reference/summarize_points.md)
  : Summarize point counts and percent cover
- [`summarize_images()`](https://el-cordero.github.io/pointcoral/reference/summarize_images.md)
  : Summarize points at image level
- [`summarize_transects()`](https://el-cordero.github.io/pointcoral/reference/summarize_transects.md)
  : Summarize points at transect level
- [`summarize_sites()`](https://el-cordero.github.io/pointcoral/reference/summarize_sites.md)
  : Summarize points at site level
- [`write_summary_tables()`](https://el-cordero.github.io/pointcoral/reference/write_summary_tables.md)
  : Write ecological summary tables

## Export

- [`split_ml_points()`](https://el-cordero.github.io/pointcoral/reference/split_ml_points.md)
  : Split ML points into train/validation/test sets
- [`make_ml_points()`](https://el-cordero.github.io/pointcoral/reference/make_ml_points.md)
  : Make an ML-ready point-label table
- [`write_ml_points_csv()`](https://el-cordero.github.io/pointcoral/reference/write_ml_points_csv.md)
  : Write ML point CSV files
- [`extract_point_patches()`](https://el-cordero.github.io/pointcoral/reference/extract_point_patches.md)
  : Extract point-centered image patches
- [`make_sparse_masks()`](https://el-cordero.github.io/pointcoral/reference/make_sparse_masks.md)
  : Create sparse semantic segmentation masks from point labels
- [`export_coralnet_points()`](https://el-cordero.github.io/pointcoral/reference/export_coralnet_points.md)
  : Export point labels in CoralNet's annotation CSV format
- [`export_yolo_classification()`](https://el-cordero.github.io/pointcoral/reference/export_yolo_classification.md)
  : Export YOLO-style classification patches
- [`export_segformer_sparse()`](https://el-cordero.github.io/pointcoral/reference/export_segformer_sparse.md)
  : Export SegFormer-style sparse masks

## Full workflow

- [`run_pointcoral()`](https://el-cordero.github.io/pointcoral/reference/run_pointcoral.md)
  : Run the full pointcoral workflow from folders
- [`write_pointcoral_dataset()`](https://el-cordero.github.io/pointcoral/reference/write_pointcoral_dataset.md)
  : Write a complete pointcoral dataset from imported points

## Package

- [`pointcoral`](https://el-cordero.github.io/pointcoral/reference/pointcoral-package.md)
  [`pointcoral-package`](https://el-cordero.github.io/pointcoral/reference/pointcoral-package.md)
  : pointcoral: Point-Count Processing for Coral Photoquadrats
