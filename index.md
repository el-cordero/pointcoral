# pointcoral

pointcoral reads Coral Point Count with Excel extensions (CPCe)
annotations and turns them into tidy point tables, percent cover
summaries, quality control overlays, and training data for image models.
Everything runs in R on your own files.

![Three panels of a mesophotic photoquadrat. Left, expert CPCe points
colored by class. Middle, a dense benthic map predicted from those
points. Right, the map over the
photo.](reference/figures/points-to-dense-map.jpg)

_(Expert CPCe points (left) were exported with pointcoral and used to train a dense benthic map (middle, right) in [Cordero and Sherman (2026)](https://doi.org/10.3390/jmse14232318).)

## Installation

``` r

install.packages("pointcoral")

# development version
# install.packages("pak")
pak::pak("el-cordero/pointcoral")
```

## Example

The package ships with two CPCe files, their photos, and an example
crosswalk.

``` r

library(pointcoral)

ex <- system.file("extdata", package = "pointcoral")

points <- read_cpce_folder(ex, image_root = ex, recursive = FALSE) |>
  add_image_metadata(pattern = "^(.*)-([0-9]+)$", fields = c("transect", "frame"))

crosswalk <- read_label_crosswalk(file.path(ex, "pointcoral_example_crosswalk.csv"))
points <- standardize_labels(points, crosswalk)

summarize_sites(points, class_col = "major_category")[, c("site", "major_category", "percent")]
#> # A tibble: 12 × 3
#>    site             major_category               percent
#>    <chr>            <chr>                          <dbl>
#>  1 Hole in the Wall CORAL (C)                          5
#>  2 Hole in the Wall CORALLINE ALGAE (CA)              18
#>  3 Hole in the Wall MACROALGAE (MA)                   11
#>  4 Hole in the Wall PEYSSONNELIACEAE                  16
#>  5 Hole in the Wall SAND, PAVEMENT, RUBBLE (SPR)      23
#>  6 Hole in the Wall SPONGES (S)                       27
#>  7 Hoyo Terrace     CORAL (C)                          5
#>  8 Hoyo Terrace     CORALLINE ALGAE (CA)              13
#>  9 Hoyo Terrace     MACROALGAE (MA)                    7
#> 10 Hoyo Terrace     PEYSSONNELIACEAE                   7
#> 11 Hoyo Terrace     SAND, PAVEMENT, RUBBLE (SPR)      51
#> 12 Hoyo Terrace     SPONGES (S)                       17
```

One call writes the full set of tables, overlays, labels, patches, and
masks.

``` r

run_pointcoral(
  cpce_dir = "cpce_files",
  image_root = "photos",
  out_dir = "pointcoral_output",
  crosswalk_path = "crosswalk.csv",
  metadata = "image_metadata.csv"
)
```

## Main functions

| Step | Functions |
|:---|:---|
| Import | [`read_cpce_file()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_file.md), [`read_cpce_folder()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_folder.md), [`read_cpce_output_raw_tabs()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_output_raw_tabs.md) |
| Organize | [`add_image_metadata()`](https://el-cordero.github.io/pointcoral/reference/add_image_metadata.md), [`read_label_crosswalk()`](https://el-cordero.github.io/pointcoral/reference/read_label_crosswalk.md), [`standardize_labels()`](https://el-cordero.github.io/pointcoral/reference/standardize_labels.md) |
| Check | [`validate_points()`](https://el-cordero.github.io/pointcoral/reference/validate_points.md), [`check_crosswalk()`](https://el-cordero.github.io/pointcoral/reference/check_crosswalk.md), [`write_qc_overlays()`](https://el-cordero.github.io/pointcoral/reference/write_qc_overlays.md) |
| Summarize | [`summarize_images()`](https://el-cordero.github.io/pointcoral/reference/summarize_images.md), [`summarize_transects()`](https://el-cordero.github.io/pointcoral/reference/summarize_transects.md), [`summarize_sites()`](https://el-cordero.github.io/pointcoral/reference/summarize_sites.md) |
| Export | [`make_ml_points()`](https://el-cordero.github.io/pointcoral/reference/make_ml_points.md), [`split_ml_points()`](https://el-cordero.github.io/pointcoral/reference/split_ml_points.md), [`extract_point_patches()`](https://el-cordero.github.io/pointcoral/reference/extract_point_patches.md), [`make_sparse_masks()`](https://el-cordero.github.io/pointcoral/reference/make_sparse_masks.md), [`export_coralnet_points()`](https://el-cordero.github.io/pointcoral/reference/export_coralnet_points.md) |

## Citation

Please cite the package and, if relevant, the article. Run
`citation("pointcoral")` for both entries.

Cordero, E. (2026). *pointcoral: Local Point-Count Processing for Coral
Photoquadrats*. R package.
<https://doi.org/10.32614/CRAN.package.pointcoral>

Cordero, E., and Sherman, C. E. (2026). Dense Benthic Maps of Mesophotic
Coral Ecosystems from Legacy Point Counts Using DINO Vision Transformer
Features. *Journal of Marine Science and Engineering*, 14(23), 2318.
<https://doi.org/10.3390/jmse14232318>
