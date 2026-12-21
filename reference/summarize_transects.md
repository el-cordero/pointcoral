# Summarize points at transect level

Mean image-level cover per transect, with its standard deviation and
standard error across images. Requires a populated `transect` column;
see
[`add_image_metadata()`](https://el-cordero.github.io/pointcoral/reference/add_image_metadata.md).

## Usage

``` r
summarize_transects(
  points,
  class_col = "major_category",
  exclude = NULL,
  use_include = TRUE,
  unit = "image_id",
  complete = TRUE
)
```

## Arguments

- points:

  A tidy point table.

- class_col:

  Class/label column to summarize.

- exclude:

  Optional class labels (values of `class_col`) to drop from the summary
  and its denominators.

- use_include:

  Whether to drop rows where `include_in_analysis` is `FALSE`.

- unit:

  Sampling-unit column averaged within groups, or `NULL` to pool points.

- complete:

  Whether to add zero-count rows for classes absent from a group.

## Value

A transect-level summary tibble.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
pts <- add_image_metadata(
  read_cpce_file(cpc),
  pattern = "^(.*)-([0-9]+)$", fields = c("transect", "frame")
)
summarize_transects(pts, class_col = "raw_label")
#> # A tibble: 10 × 11
#>    site  transect raw_label     n n_points n_excluded n_units percent sd_percent
#>    <chr> <chr>    <chr>     <int>    <int>      <int>   <int>   <dbl>      <dbl>
#>  1 Hole… HIW_158… AA            4      100          0       1       4         NA
#>  2 Hole… HIW_158… CALG         18      100          0       1      18         NA
#>  3 Hole… HIW_158… LOBO          8      100          0       1       8         NA
#>  4 Hole… HIW_158… P             2      100          0       1       2         NA
#>  5 Hole… HIW_158… PEFL          7      100          0       1       7         NA
#>  6 Hole… HIW_158… PEYS          9      100          0       1       9         NA
#>  7 Hole… HIW_158… S            21      100          0       1      21         NA
#>  8 Hole… HIW_158… SPO          27      100          0       1      27         NA
#>  9 Hole… HIW_158… SS            1      100          0       1       1         NA
#> 10 Hole… HIW_158… TURF          3      100          0       1       3         NA
#> # ℹ 2 more variables: se_percent <dbl>, percent_pooled <dbl>
```
