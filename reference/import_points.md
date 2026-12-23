# Import points from any point count program

Reads one or more files into the same table, whatever program made them.
CPCe files, CPCe Excel workbooks, and CoralNet files are recognized
automatically. For any other program, export a table with one row per
point and tell `columns` which column is which.

## Usage

``` r
import_points(
  path,
  columns = NULL,
  photos = NULL,
  units = c("pixel", "fraction"),
  first_pixel = 0,
  format = NULL
)
```

## Arguments

- path:

  A file, several files, or a folder.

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

## Value

A point table. Points from a CPCe Excel workbook have labels but no
positions, because CPCe does not write positions there.

## Pixel numbering

pointcoral counts pixels from 0. Some programs count from 1, including
CoralNet exports made before it changed its numbering. Set
`first_pixel = 1` for those files. The importer warns when positions
only make sense counted from 1.

## Examples

``` r
# A table from another program
f <- tempfile(fileext = ".csv")
write.csv(data.frame(
  File = "HIW_158_W_U-1.jpg", PosX = c(10, 400), PosY = c(20, 300),
  Taxon = c("Sponge", "Sand")
), f, row.names = FALSE)
import_points(
  f,
  columns = c(photo = "File", x = "PosX", y = "PosY", label = "Taxon"),
  photos = system.file("extdata", package = "pointcoral")
)
#> # A tibble: 2 × 29
#>   project_id site  transect survey_date image_id  image_file image_path point_id
#>   <chr>      <chr> <chr>    <date>      <chr>     <chr>      <chr>         <int>
#> 1 NA         NA    NA       NA          HIW_158_… HIW_158_W… /home/run…        1
#> 2 NA         NA    NA       NA          HIW_158_… HIW_158_W… /home/run…        2
#> # ℹ 21 more variables: cpce_x <dbl>, cpce_y <dbl>, cpce_width <dbl>,
#> #   cpce_height <dbl>, image_width <int>, image_height <int>, x_px <int>,
#> #   y_px <int>, raw_code <chr>, raw_label <chr>, full_label <chr>,
#> #   clean_label <chr>, label_class <chr>, major_category <chr>, ml_class <chr>,
#> #   class_id <int>, reviewer <chr>, notes <chr>, note <chr>,
#> #   source_format <chr>, source_file <chr>
```
