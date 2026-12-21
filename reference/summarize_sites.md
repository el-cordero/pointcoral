# Summarize points at site level

Mean image-level cover per site, with its standard deviation and
standard error across images. Use `unit = "transect"` to average
transect means instead when transects are the replicate.

## Usage

``` r
summarize_sites(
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

A site-level summary tibble.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
summarize_sites(read_cpce_file(cpc), class_col = "raw_label")
#> # A tibble: 10 × 10
#>    site           raw_label     n n_points n_excluded n_units percent sd_percent
#>    <chr>          <chr>     <int>    <int>      <int>   <int>   <dbl>      <dbl>
#>  1 Hole in the W… AA            4      100          0       1       4         NA
#>  2 Hole in the W… CALG         18      100          0       1      18         NA
#>  3 Hole in the W… LOBO          8      100          0       1       8         NA
#>  4 Hole in the W… P             2      100          0       1       2         NA
#>  5 Hole in the W… PEFL          7      100          0       1       7         NA
#>  6 Hole in the W… PEYS          9      100          0       1       9         NA
#>  7 Hole in the W… S            21      100          0       1      21         NA
#>  8 Hole in the W… SPO          27      100          0       1      27         NA
#>  9 Hole in the W… SS            1      100          0       1       1         NA
#> 10 Hole in the W… TURF          3      100          0       1       3         NA
#> # ℹ 2 more variables: se_percent <dbl>, percent_pooled <dbl>
```
