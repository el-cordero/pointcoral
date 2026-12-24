# Export points for other programs

Writes files to `7_exports`, using the current labels and positions.

## Usage

``` r
export_points(
  project,
  to = c("coralnet", "table", "training"),
  grouping = "group",
  ...
)
```

## Arguments

- project:

  A project.

- to:

  `"coralnet"`, `"table"` (one plain CSV that any program can read), or
  `"training"` (labels, patches, and masks for image models).

- grouping:

  Grouping used as the class for `"training"`.

- ...:

  For `"training"`, passed to
  [`write_pointcoral_dataset()`](https://el-cordero.github.io/pointcoral/reference/write_pointcoral_dataset.md).

## Value

Path of the file or folder.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Export_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
export_points(project, "coralnet")
#> [1] "/tmp/RtmpF4o1JP/Export_Example/7_exports/coralnet/coralnet_points.csv"
```
