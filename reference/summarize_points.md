# Summarize point counts and percent cover

Counts point labels by grouping variables and returns percent cover
within each group.

## Usage

``` r
summarize_points(
  points,
  by = c("site", "transect", "image_id"),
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

- by:

  Grouping columns. Missing columns are ignored.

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

A summary tibble with `n`, `n_points`, `n_excluded`, and `percent`;
aggregated summaries also contain `n_units`, `sd_percent`, `se_percent`,
and `percent_pooled`.

## Which points count

Points are dropped from both the numerator and the denominator when
their label is missing, when `include_in_analysis` is `FALSE` (set by
the crosswalk, for example for tape, wand, and shadow), or when their
label is listed in `exclude`. Percentages therefore sum to 100 within
each group. `n_points` is the number of retained points and `n_excluded`
the number dropped.

## Aggregating across images

When `unit` (default `"image_id"`) is present and is not one of the `by`
columns, cover is first computed for each unit and then averaged across
units within each group. `percent` is that mean, with `sd_percent`,
`se_percent` (standard deviation divided by the square root of
`n_units`), and `n_units`. `percent_pooled` gives the percentage of all
retained points in the group for comparison. Treating images as the
replicate is the usual design for photoquadrat surveys; set
`unit = NULL` to pool points instead.

With `complete = TRUE`, every class observed anywhere in the retained
data appears in every group, with zero counts where it was not recorded,
so means and standard errors include the zeros.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
pts <- read_cpce_file(cpc)
summarize_points(pts, by = "image_id", class_col = "raw_label")
#> # A tibble: 10 × 6
#>    image_id      raw_label     n n_points n_excluded percent
#>    <chr>         <chr>     <int>    <int>      <int>   <dbl>
#>  1 HIW_158_W_U-1 AA            4      100          0       4
#>  2 HIW_158_W_U-1 CALG         18      100          0      18
#>  3 HIW_158_W_U-1 LOBO          8      100          0       8
#>  4 HIW_158_W_U-1 P             2      100          0       2
#>  5 HIW_158_W_U-1 PEFL          7      100          0       7
#>  6 HIW_158_W_U-1 PEYS          9      100          0       9
#>  7 HIW_158_W_U-1 S            21      100          0      21
#>  8 HIW_158_W_U-1 SPO          27      100          0      27
#>  9 HIW_158_W_U-1 SS            1      100          0       1
#> 10 HIW_158_W_U-1 TURF          3      100          0       3
```
