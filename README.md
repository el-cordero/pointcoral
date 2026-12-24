
# pointcoral <img src="man/figures/logo.png" align="right" height="138" alt="pointcoral logo" class="github-readme-logo" />

<!-- badges: start -->

[![CRAN
status](https://www.r-pkg.org/badges/version/pointcoral)](https://CRAN.R-project.org/package=pointcoral)
[![R-CMD-check](https://github.com/el-cordero/pointcoral/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/el-cordero/pointcoral/actions/workflows/R-CMD-check.yaml)
[![DOI](https://img.shields.io/badge/DOI-10.32614%2FCRAN.package.pointcoral-blue)](https://doi.org/10.32614/CRAN.package.pointcoral)
<!-- badges: end -->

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
| Import | `add_points()`, `add_photos()`, `import_points()`, `read_cpce_folder()` |
| Label | `place_points()`, `relabel_points()`, `move_points()`, `undo_edit()` |
| Name and group | `set_labels()`, `set_groups()`, `set_photo_info()` |
| Check | `find_issues()`, `check_photos()`, `write_overlays()`, `validate_points()` |
| Photos | `plot_contact_sheet()`, `arrange_strip()`, `cut_transect()`, `correct_color()`, `measure_area()` |
| Results | `write_results()`, `write_report()`, `summarize_sites()`, `summarize_diversity()` |
| Export | `export_points()`, `write_pointcoral_dataset()` |

<img src="man/figures/points-to-dense-map.jpg" alt="Three panels of a mesophotic photoquadrat. Left, expert points colored by class. Middle, a dense benthic map predicted from those points. Right, the map over the photo." width="100%" />

<sub>Expert points (left) were exported with pointcoral and used to
train a dense benthic map (middle, right) in [Cordero and Sherman
(2026)](https://doi.org/10.3390/jmse14232318).</sub>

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
