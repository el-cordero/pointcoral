# Add points to a project

Imports points from any program (see
[`import_points()`](https://el-cordero.github.io/pointcoral/reference/import_points.md)),
copies the original files into the project, and adds any photos found
with them.

## Usage

``` r
add_points(
  project,
  path,
  columns = NULL,
  photos = NULL,
  units = "pixel",
  first_pixel = 0,
  format = NULL,
  replace = FALSE,
  copy_photos = FALSE
)
```

## Arguments

- project:

  A project.

- path:

  Files or folder to import.

- columns:

  Named character vector that matches your columns to pointcoral's:
  `photo`, `x`, `y`, `label`, and optionally `point`, `note`, and
  `expert`. For example
  `c(photo = "File", x = "PosX", y = "PosY", label = "Taxon")`. Leave it
  out to let pointcoral guess from common names.

- photos:

  Folder that holds the photos. Defaults to the folder of the files.

- units:

  `"pixel"` (default) or `"fraction"` when positions run from 0 to 1
  across the photo.

- first_pixel:

  `0` (default) or `1`.

- format:

  Skip detection by naming the format; see
  [`detect_point_format()`](https://el-cordero.github.io/pointcoral/reference/detect_point_format.md).

- replace:

  Whether to replace the points of photos that already have some. A
  backup is made first.

- copy_photos:

  Whether to copy photos into the project.

## Value

The project.

## Details

Photos that already have points are skipped unless `replace = TRUE`, so
importing the same folder twice does no harm.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Points_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
project
#> Points_Example
#> /tmp/RtmpF4o1JP/Points_Example
#> • 2 photos, 0 reviewed
#> • 200 points, 0 without a label, 0 flagged
#> • 15 labels, 0 edits
```
