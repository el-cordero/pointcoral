# Get started with pointcoral

A project keeps one study in one folder. Everything is saved as you go.

## The project folder

``` r

library(pointcoral)

project <- create_project(file.path(tempdir(), "My_Reef"))
list.files(project$path)
#>  [1] "1_photos"             "2_original_data"      "3_points"            
#>  [4] "4_quality_check"      "5_composites"         "6_results"           
#>  [7] "7_exports"            "Open_project.R"       "project_settings.csv"
#> [10] "START_HERE.html"
```

Open `START_HERE.html` to see what is done and what comes next. The
numbered folders follow the order of the work. Files you import are
copied to `2_original_data` and never change.

## Import points and photos

[`add_points()`](https://el-cordero.github.io/pointcoral/reference/add_points.md)
reads CPCe files, CPCe workbooks, CoralNet files, and tables from any
other program. Photos in the same folder are found by name.

``` r

example_dir <- system.file("extdata", package = "pointcoral")

project <- add_points(project, example_dir)
project
#> My_Reef
#> /tmp/RtmppBzCdf/My_Reef
#> • 2 photos, 0 reviewed
#> • 200 points, 0 without a label, 0 flagged
#> • 15 labels, 0 edits
```

For another program, say which column holds what. See [Points from other
programs](https://el-cordero.github.io/pointcoral/articles/other-programs.html).

To start from photos alone, use
[`add_photos()`](https://el-cordero.github.io/pointcoral/reference/add_photos.md)
and then
[`place_points()`](https://el-cordero.github.io/pointcoral/reference/place_points.md).

## Describe the photos

Site, transect, and depth decide how cover is averaged. Take them from
the photo names or from a table.

``` r

project <- set_photo_info(project, pattern = "^(.*)-[0-9]+$", fields = "transect")
project$photos[c("image_id", "site", "transect", "depth_m")]
#> # A tibble: 2 × 4
#>   image_id      site             transect    depth_m
#>   <chr>         <chr>            <chr>         <dbl>
#> 1 HIW_158_W_U-1 Hole in the Wall HIW_158_W_U      48
#> 2 H_211_E_U-1   Hoyo Terrace     H_211_E_U        67
```

## Name and group the labels

[`set_labels()`](https://el-cordero.github.io/pointcoral/reference/set_labels.md)
reads your code list.
[`set_groups()`](https://el-cordero.github.io/pointcoral/reference/set_labels.md)
puts labels into the categories you want in the results. A label that
you leave out stays on its own, and you can regroup at any time.

``` r

project <- set_labels(project, file.path(example_dir, "pointcoral_example_crosswalk.csv"))

project <- set_groups(
  project,
  list(
    Coral = c("AA", "MFRN", "MME"),
    Algae = c("CALG", "LOBO", "MICR", "PEYS", "PEFL", "PEGI", "PEME", "TURF"),
    Sediment = c("S", "P")
  ),
  grouping = "Simple"
)
```

## Fix points

Every edit is saved with the old value, the time, and the reason.

``` r

project <- relabel_points(project, "H_211_E_U-1", 8, "P", reason = "Second look")
project <- flag_points(project, "H_211_E_U-1", 9, note = "Check with an expert")
project <- undo_edit(project)
project$history[c("action", "point_id", "old_label", "new_label", "reason", "undone")]
#> # A tibble: 2 × 6
#>   action  point_id old_label new_label reason      undone
#>   <chr>      <int> <chr>     <chr>     <chr>       <lgl> 
#> 1 relabel        8 S         P         Second look FALSE 
#> 2 flag           9 S         S         NA          TRUE
```

## Write results

``` r

results <- write_results(project, grouping = "Simple")

cover <- results[["Cover by site"]]
knitr::kable(cover[c("site", "category", "n_photos", "percent", "se_percent")], digits = 1)
```

| site             | category            | n_photos | percent | se_percent |
|:-----------------|:--------------------|---------:|--------:|-----------:|
| Hole in the Wall | Algae               |        1 |      45 |         NA |
| Hole in the Wall | Coral               |        1 |       4 |         NA |
| Hole in the Wall | Sediment            |        1 |      23 |         NA |
| Hole in the Wall | Siderastrea siderea |        1 |       1 |         NA |
| Hole in the Wall | Sponge              |        1 |      27 |         NA |
| Hoyo Terrace     | Algae               |        1 |      27 |         NA |
| Hoyo Terrace     | Coral               |        1 |       5 |         NA |
| Hoyo Terrace     | Sediment            |        1 |      51 |         NA |
| Hoyo Terrace     | Siderastrea siderea |        1 |       0 |         NA |
| Hoyo Terrace     | Sponge              |        1 |      17 |         NA |

The same tables are in `6_results/Results.xlsx`, with a chart beside
them.
[`write_report()`](https://el-cordero.github.io/pointcoral/reference/write_report.md)
adds a report with methods text, and
[`export_points()`](https://el-cordero.github.io/pointcoral/reference/export_points.md)
writes files for CoralNet and model training. Each example site has one
photo, so the standard error is missing here.

Close R whenever you like.
[`open_project()`](https://el-cordero.github.io/pointcoral/reference/open_project.md)
brings everything back.
