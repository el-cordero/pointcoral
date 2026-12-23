# Split ML points into train/validation/test sets

Assigns split labels by image, transect, or site to avoid leakage.
Splits are reproducible with `seed`.

## Usage

``` r
split_ml_points(
  points,
  split_by = c("image", "transect", "site"),
  train = 0.7,
  val = 0.15,
  test = 0.15,
  seed = 1,
  class_col = "ml_class"
)
```

## Arguments

- points:

  A tidy point table.

- split_by:

  One of `"image"`, `"transect"`, or `"site"`.

- train, val, test:

  Split proportions.

- seed:

  Random seed.

- class_col:

  Label column used for the class-coverage check, or `NULL` to skip it.

## Value

The input table with `split` and `split_unit` columns. The
class-coverage table is attached as the `"split_check"` attribute.

## Details

Neighbouring photoquadrats along a transect often overlap or share
conditions, so an image-level split can place near-duplicate scenes in
both training and test data. Prefer `split_by = "transect"` (or
`"site"`) once that structure has been added with
[`add_image_metadata()`](https://el-cordero.github.io/pointcoral/reference/add_image_metadata.md).
The function stops if the requested column is empty and warns when a
split is empty or when classes present in the data are missing from the
validation or test set.

## Examples

``` r
example_dir <- system.file("extdata", package = "pointcoral")
pts <- read_cpce_folder(example_dir, image_root = example_dir, recursive = FALSE)
split_ml_points(pts, split_by = "image", train = 0.5, val = 0, test = 0.5)
#> Warning: 4 classes are absent from the "test" split (column raw_label).
#> ℹ "AA", "PEFL", "SS", and "TURF"
#> # A tibble: 200 × 45
#>    project_id site  transect survey_date image_id image_file image_path point_id
#>    <chr>      <chr> <chr>    <date>      <chr>    <chr>      <chr>         <int>
#>  1 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        1
#>  2 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        2
#>  3 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        3
#>  4 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        4
#>  5 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        5
#>  6 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        6
#>  7 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        7
#>  8 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        8
#>  9 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        9
#> 10 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…       10
#> # ℹ 190 more rows
#> # ℹ 37 more variables: cpce_x <dbl>, cpce_y <dbl>, cpce_width <dbl>,
#> #   cpce_height <dbl>, image_width <int>, image_height <int>, x_px <int>,
#> #   y_px <int>, raw_code <chr>, raw_label <chr>, full_label <chr>,
#> #   clean_label <chr>, label_class <chr>, major_category <chr>, ml_class <chr>,
#> #   class_id <int>, reviewer <chr>, notes <chr>, cpce_point_label <chr>,
#> #   cpce_note_type <chr>, depth_m <dbl>, cpc_file <chr>, codefile_path <chr>, …
```
