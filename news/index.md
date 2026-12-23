# Changelog

## pointcoral 0.3.0

pointcoral now covers the whole job, from photos to results, and works
with any point count program.

### New

- Projects keep a study in one numbered folder. Every change is saved at
  once, with an edit history, undo, and backups. See
  [`create_project()`](https://el-cordero.github.io/pointcoral/reference/create_project.md).
- [`import_points()`](https://el-cordero.github.io/pointcoral/reference/import_points.md)
  and
  [`add_points()`](https://el-cordero.github.io/pointcoral/reference/add_points.md)
  read CPCe files, CPCe workbooks, CoralNet files, and tables from any
  other program.
- [`read_label_list()`](https://el-cordero.github.io/pointcoral/reference/read_label_list.md)
  reads CPCe code files and label tables.
  [`group_labels()`](https://el-cordero.github.io/pointcoral/reference/group_labels.md)
  and
  [`set_groups()`](https://el-cordero.github.io/pointcoral/reference/set_labels.md)
  let you decide the categories, and keep several sets of them.
- [`place_points()`](https://el-cordero.github.io/pointcoral/reference/place_points.md)
  places random, stratified, or gridded points on new photos.
- [`plot_contact_sheet()`](https://el-cordero.github.io/pointcoral/reference/plot_contact_sheet.md),
  [`arrange_strip()`](https://el-cordero.github.io/pointcoral/reference/arrange_strip.md),
  [`draw_strip()`](https://el-cordero.github.io/pointcoral/reference/draw_strip.md),
  and
  [`locate_on_strip()`](https://el-cordero.github.io/pointcoral/reference/draw_strip.md)
  show photos together, line up overlapping neighbors, and find points
  counted twice.
- [`cut_transect()`](https://el-cordero.github.io/pointcoral/reference/cut_transect.md)
  cuts a mosaic into quadrats.
  [`plan_quadrats()`](https://el-cordero.github.io/pointcoral/reference/plan_quadrats.md)
  makes a field sheet.
- [`check_photos()`](https://el-cordero.github.io/pointcoral/reference/check_photos.md)
  finds dark, blurry, damaged, and repeated photos.
  [`correct_color()`](https://el-cordero.github.io/pointcoral/reference/correct_color.md)
  reduces the blue and green cast.
- [`photo_scale()`](https://el-cordero.github.io/pointcoral/reference/photo_scale.md),
  [`measure_length()`](https://el-cordero.github.io/pointcoral/reference/photo_scale.md),
  and
  [`measure_area()`](https://el-cordero.github.io/pointcoral/reference/photo_scale.md)
  measure on photos. In a project,
  [`add_measurement()`](https://el-cordero.github.io/pointcoral/reference/set_photo_scale.md)
  and
  [`update_measurement()`](https://el-cordero.github.io/pointcoral/reference/set_photo_scale.md)
  keep outlines and lengths. They can be drawn before a scale is set,
  and are then reported as a share of the photo or in pixels.
- [`find_issues()`](https://el-cordero.github.io/pointcoral/reference/project_status.md)
  lists what needs attention in a project, and
  [`project_steps()`](https://el-cordero.github.io/pointcoral/reference/project_status.md)
  what is done and what comes next.
- [`preview_points()`](https://el-cordero.github.io/pointcoral/reference/preview_points.md)
  shows what is in point files before you import them.
- [`note_points()`](https://el-cordero.github.io/pointcoral/reference/move_points.md)
  adds notes to points, such as a disease code.
- [`summarize_notes()`](https://el-cordero.github.io/pointcoral/reference/summarize_notes.md),
  [`summarize_diversity()`](https://el-cordero.github.io/pointcoral/reference/summarize_diversity.md),
  and
  [`plan_sample_size()`](https://el-cordero.github.io/pointcoral/reference/plan_sample_size.md).
- [`write_results()`](https://el-cordero.github.io/pointcoral/reference/write_results.md)
  writes one Excel workbook, and
  [`write_report()`](https://el-cordero.github.io/pointcoral/reference/write_report.md)
  a report in HTML or Word.

### Fixed

- The example crosswalk had wrong or incomplete names for 19 codes. For
  example, `AP` is *Acropora palmata*, `MAR` is *Manicina areolata*, and
  `ML` is *Mycetophyllia lamarckiana*. All names now match the source
  list. `AMP`, `HALI`, and `POR`, which that list places in more than
  one category, are kept separate so that you can group them. The class
  IDs of `AMP` and `POR` changed.
- Photos are found whatever the case of their file extension. When a
  photo name occurs in several folders, the photo beside the point file
  is used.
- Photos renamed after labeling in CPCe are recognized by their exact
  size.
- Two files with the same points for one photo are counted once, with a
  warning.
- Damaged `.cpc` files and photos are named in a clear message and do
  not stop the rest.
- Points on the border of a CPCe photo no longer fall one pixel outside
  it.
- Long runs over many photos no longer stall when image memory fills up.

## pointcoral 0.2.0

CRAN release: 2026-12-21

This release corrects several behaviours that changed results in 0.1.0.
Re-run analyses made with 0.1.0 before comparing them with new output.

### Breaking changes and corrections

- [`read_cpce_file()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_file.md)
  now scales CPCe coordinates by the image width and height stored in
  the `.cpc` header (CPCe units, 15 per pixel) instead of the largest
  annotation-border (ROI) vertex. The two agree when the border covers
  the whole image, as in the bundled examples (\< 0.5 px difference),
  but the old rule misplaced every point when the border was drawn
  inside the frame. `scale_by = "roi"` reproduces the old behaviour. A
  new `inside_roi` column flags points outside the border.
- `x_px` and `y_px` are now documented and used consistently as
  **0-based** pixel indices (0 to width - 1), the convention used by
  CoralNet, `magick`, and most Python libraries. Points are assigned to
  the pixel that contains them. Validation, patch cropping, sparse
  masks, overlays, and the CoralNet export all use this convention; in
  0.1.0 they disagreed by one pixel.
- [`read_cpce_file()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_file.md)
  no longer sets `transect` to the image ID, which made transect
  summaries identical to image summaries and transect splits identical
  to image splits. `transect` is now missing until supplied with the new
  [`add_image_metadata()`](https://el-cordero.github.io/pointcoral/reference/add_image_metadata.md).
  A `depth_m` column is parsed from folders such as `48 meters`.
- Label rows in `.cpc` files are joined to coordinates by position, and
  a CPCe code of `"NA"` (for example *Neogoniolithon accretum*) is no
  longer read as a missing value.
- [`summarize_points()`](https://el-cordero.github.io/pointcoral/reference/summarize_points.md)
  and friends drop points with `include_in_analysis = FALSE` and
  unlabeled points from both numerator and denominator, accept an
  `exclude` vector of classes, and include zero-cover classes
  (`complete = TRUE`). Transect- and site-level summaries now report the
  mean of image-level cover with `sd_percent`, `se_percent`, and
  `n_units`, plus `percent_pooled`; `unit = NULL` restores pooling.
- The bundled example crosswalk marks tape, wand, and shadow
  (`TAPE, WAND, SHADOW (TWS)`) as `include_in_analysis = FALSE`,
  following the CPCe convention of excluding them from cover
  denominators.
- [`make_class_lookup()`](https://el-cordero.github.io/pointcoral/reference/make_class_lookup.md)
  errors when a label carries more than one class ID, assigns new IDs
  after the largest existing one instead of leaving gaps as `NA`, and
  reassigns IDs when the existing ones belong to a different class
  column.
- Class IDs are assigned before `include_in_ml` filtering and can be
  fixed across datasets with a new `class_lookup` argument in
  [`make_ml_points()`](https://el-cordero.github.io/pointcoral/reference/make_ml_points.md),
  [`extract_point_patches()`](https://el-cordero.github.io/pointcoral/reference/extract_point_patches.md),
  [`make_sparse_masks()`](https://el-cordero.github.io/pointcoral/reference/make_sparse_masks.md),
  `export_*()` helpers, and
  [`write_pointcoral_dataset()`](https://el-cordero.github.io/pointcoral/reference/write_pointcoral_dataset.md).
- [`make_sparse_masks()`](https://el-cordero.github.io/pointcoral/reference/make_sparse_masks.md)
  no longer reserves background value 0 by default
  (`background_index = NULL`), because crosswalk class IDs usually start
  at 0. It checks that class IDs fit 8-bit PNGs and differ from
  `ignore_index`, assigns each pixel to its nearest point so output does
  not depend on row order, and records `n_conflict_pixels` in the
  manifest.
- [`export_coralnet_points()`](https://el-cordero.github.io/pointcoral/reference/export_coralnet_points.md)
  writes CoralNet’s upload columns `Name`, `Row`, `Column`, `Label` with
  0-based positions and the raw CPCe code by default.

### New features

- [`add_image_metadata()`](https://el-cordero.github.io/pointcoral/reference/add_image_metadata.md)
  adds site, transect, depth, date, or any other per-image fields from a
  lookup table, a regular expression on image names, or a function.
- [`write_pointcoral_dataset()`](https://el-cordero.github.io/pointcoral/reference/write_pointcoral_dataset.md)
  and
  [`run_pointcoral()`](https://el-cordero.github.io/pointcoral/reference/run_pointcoral.md)
  gain `metadata`, `split_by`, split proportions, `seed`,
  `class_lookup`, and `exclude_classes`. By default they split by
  transect when transects are recorded and warn when they must fall back
  to image-level splits.
- [`split_ml_points()`](https://el-cordero.github.io/pointcoral/reference/split_ml_points.md)
  stops when the requested split column is empty and warns when a split
  receives no units or when classes are missing from the validation or
  test set; the coverage table is returned as the `"split_check"`
  attribute and written to `ml/split_check.csv`.
- [`validate_points()`](https://el-cordero.github.io/pointcoral/reference/validate_points.md)
  reports points outside the ROI, CPCe/image aspect-ratio mismatches,
  and missing site or transect information.
- [`read_cpce_folder()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_folder.md)
  never re-imports pointcoral’s own outputs: it skips folders marked
  with `.pointcoral_output` and files with pointcoral output names, and
  gains an `exclude` pattern.

### Performance

- Sparse-mask disks are painted with a vectorized stencil instead of a
  per-pixel R loop.
- `extract_point_patches(edge = "pad")` pads each image once rather than
  once per point.

### Citation and documentation

- Added the article describing pointcoral’s use for dense benthic
  mapping of mesophotic coral ecosystems: Cordero, E., & Sherman, C. E.
  (2026), *Journal of Marine Science and Engineering*, 14(23), 2318,
  <doi:10.3390/jmse14232318>, to `citation("pointcoral")`,
  `CITATION.cff`, the README, and the website.
- Redesigned the website with a lighter theme, a shorter home page, and
  shorter articles. The citation page now lists only what to cite.
- Removed Finder/iCloud conflict copies (files ending in ” 2”) and added
  ignore rules so they cannot be built into the package again.

## pointcoral 0.1.0

CRAN release: 2026-06-19

### Initial CRAN submission candidate

- Added CPCe `.cpc` import, image matching, label crosswalk support,
  ecological summaries, ML point CSV export, point patch extraction,
  sparse mask creation, QC overlays, and high-level workflow wrappers.
- Added sample CPCe/image fixtures and an example editable crosswalk.
- Added
  [`read_cpce_output_raw_tabs()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_output_raw_tabs.md)
  for extracting CPCe output workbook sheets ending in `_raw`, adding
  image names from sheet names, preserving CPCe point order with
  `point_index`, preserving CPCe group codes, and adding full
  `major_category` values.
- Added a Bootstrap 5 pkgdown website with a beginner route, grouped
  function reference, workflow examples, scientific interpretation
  guidance, citation information, and accessible coral-themed styling.
- Added source-controlled README generation, contributor and support
  policies, cross-platform R CMD check, pkgdown deployment, and optional
  OIDC Codecov workflows.
