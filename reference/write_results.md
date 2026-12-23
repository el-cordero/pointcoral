# Write the results of a project

Calculates cover, notes, and diversity from the current points and
writes them to `6_results`: one Excel workbook, the same tables as CSV
files, and a chart. Run it again after more edits to bring everything up
to date.

## Usage

``` r
write_results(project, grouping = "group")
```

## Arguments

- project:

  A project.

- grouping:

  Grouping to use for categories; see
  [`set_groups()`](https://el-cordero.github.io/pointcoral/reference/set_labels.md).

## Value

A named list of the tables, invisibly. Files are in `6_results`.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Results_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
write_results(project)
list.files(file.path(project$path, "6_results"))
#> [1] "Cover_by_site.png" "Results.xlsx"      "tables"           
```
