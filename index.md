# pointcoral

pointcoral takes photoquadrats from point count to results. Label points
or import them from CPCe, CoralNet, or any other program, check them
against the photos, and get percent cover tables, figures, and training
data for image models. Everything stays on your computer.

## Installation

Version 0.3.0 is the development version, described on this website.
Install it from GitHub:

``` r

# install.packages("pak")
pak::pak("el-cordero/pointcoral")
```

CRAN has the older version 0.2.0 until 0.3.0 is accepted there. It does
not have project folders, the results workbook, or reports.

## Example

The package comes with two CPCe files and their photos.

``` r

library(pointcoral)

ex <- system.file("extdata", package = "pointcoral")

project <- create_project(file.path(tempdir(), "My_Reef"))
project <- add_points(project, ex)
project <- set_labels(project, file.path(ex, "pointcoral_example_crosswalk.csv"))

results <- write_results(project)
results[["Cover by site"]][c("site", "category", "percent")]
#> # A tibble: 12 × 3
#>    site             category                     percent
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

Each project is one folder with numbered subfolders. Open
`START_HERE.html` in it to see what is done and what comes next.

## Main functions

| Step | Functions |
|:---|:---|
| Import | [`add_points()`](https://el-cordero.github.io/pointcoral/reference/add_points.md), [`add_photos()`](https://el-cordero.github.io/pointcoral/reference/add_photos.md), [`import_points()`](https://el-cordero.github.io/pointcoral/reference/import_points.md), [`read_cpce_folder()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_folder.md) |
| Label | [`place_points()`](https://el-cordero.github.io/pointcoral/reference/place_points.md), [`relabel_points()`](https://el-cordero.github.io/pointcoral/reference/move_points.md), [`move_points()`](https://el-cordero.github.io/pointcoral/reference/move_points.md), [`undo_edit()`](https://el-cordero.github.io/pointcoral/reference/move_points.md) |
| Name and group | [`set_labels()`](https://el-cordero.github.io/pointcoral/reference/set_labels.md), [`set_groups()`](https://el-cordero.github.io/pointcoral/reference/set_labels.md), [`set_photo_info()`](https://el-cordero.github.io/pointcoral/reference/set_photo_info.md) |
| Check | [`find_issues()`](https://el-cordero.github.io/pointcoral/reference/project_status.md), [`check_photos()`](https://el-cordero.github.io/pointcoral/reference/check_photos.md), [`write_overlays()`](https://el-cordero.github.io/pointcoral/reference/write_overlays.md), [`validate_points()`](https://el-cordero.github.io/pointcoral/reference/validate_points.md) |
| Photos | [`plot_contact_sheet()`](https://el-cordero.github.io/pointcoral/reference/plot_contact_sheet.md), [`arrange_strip()`](https://el-cordero.github.io/pointcoral/reference/arrange_strip.md), [`cut_transect()`](https://el-cordero.github.io/pointcoral/reference/cut_transect.md), [`correct_color()`](https://el-cordero.github.io/pointcoral/reference/correct_color.md), [`measure_area()`](https://el-cordero.github.io/pointcoral/reference/photo_scale.md) |
| Results | [`write_results()`](https://el-cordero.github.io/pointcoral/reference/write_results.md), [`write_report()`](https://el-cordero.github.io/pointcoral/reference/write_report.md), [`summarize_sites()`](https://el-cordero.github.io/pointcoral/reference/summarize_sites.md), [`summarize_diversity()`](https://el-cordero.github.io/pointcoral/reference/summarize_diversity.md) |
| Export | [`export_points()`](https://el-cordero.github.io/pointcoral/reference/export_points.md), [`write_pointcoral_dataset()`](https://el-cordero.github.io/pointcoral/reference/write_pointcoral_dataset.md) |

![Three panels of a mesophotic photoquadrat. Left, expert points colored
by class. Middle, a dense benthic map predicted from those points.
Right, the map over the
photo.](reference/figures/points-to-dense-map.jpg)

_(Expert points (left) were exported with pointcoral and used to train a dense benthic map (middle, right) in [Cordero and Sherman (2026)](https://doi.org/10.3390/jmse14232318).)

## Working with the mouse

A companion package,
[pointcoralstudio](https://el-cordero.github.io/pointcoral/articles/studio.html),
does the same work with the mouse. It is still in development.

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
