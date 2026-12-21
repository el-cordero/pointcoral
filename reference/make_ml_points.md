# Make an ML-ready point-label table

Creates a compact table suitable for patch classification or weakly
supervised segmentation workflows. Pixel coordinates are 0-based; see
[`convert_cpce_coords()`](https://el-cordero.github.io/pointcoral/reference/convert_cpce_coords.md).

## Usage

``` r
make_ml_points(
  points,
  image_root = NULL,
  class_col = "ml_class",
  class_lookup = NULL
)
```

## Arguments

- points:

  A tidy point table.

- image_root:

  Optional image root used to match image paths.

- class_col:

  Label column to use as the ML label.

- class_lookup:

  Optional data frame or CSV path with `label` and `class_id` columns,
  for example a `class_lookup.csv` written by an earlier run. Labels
  missing from the lookup cause an error.

## Value

A tibble with `image_path`, `image_id`, `x_px`, `y_px`, `label`,
`class_id`, `split`, and available metadata.

## Details

Class IDs are assigned before rows with `include_in_ml = FALSE` are
removed, so excluding a class never renumbers the others. Pass
`class_lookup` to use a fixed, versioned mapping across datasets.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
make_ml_points(read_cpce_file(cpc), class_col = "raw_label")
#> # A tibble: 100 × 21
#>    image_path         image_id  x_px  y_px label class_id split project_id site 
#>    <chr>              <chr>    <int> <int> <chr>    <int> <chr> <chr>      <chr>
#>  1 /home/runner/work… HIW_158…    19    11 SPO          7 NA    NA         Hole…
#>  2 /home/runner/work… HIW_158…     6   107 S            6 NA    NA         Hole…
#>  3 /home/runner/work… HIW_158…    26   164 CALG         1 NA    NA         Hole…
#>  4 /home/runner/work… HIW_158…    69   201 SPO          7 NA    NA         Hole…
#>  5 /home/runner/work… HIW_158…    25   242 SPO          7 NA    NA         Hole…
#>  6 /home/runner/work… HIW_158…    42   304 SPO          7 NA    NA         Hole…
#>  7 /home/runner/work… HIW_158…     2   362 PEYS         5 NA    NA         Hole…
#>  8 /home/runner/work… HIW_158…    73   451 CALG         1 NA    NA         Hole…
#>  9 /home/runner/work… HIW_158…    42   468 SPO          7 NA    NA         Hole…
#> 10 /home/runner/work… HIW_158…    18   540 LOBO         2 NA    NA         Hole…
#> # ℹ 90 more rows
#> # ℹ 12 more variables: transect <chr>, survey_date <date>, image_file <chr>,
#> #   point_id <int>, raw_code <chr>, raw_label <chr>, full_label <chr>,
#> #   clean_label <chr>, label_class <chr>, major_category <chr>, reviewer <chr>,
#> #   notes <chr>
```
