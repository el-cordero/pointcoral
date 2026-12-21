# Summarize points at image level

Summarize points at image level

## Usage

``` r
summarize_images(
  points,
  class_col = "major_category",
  exclude = NULL,
  use_include = TRUE,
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

- complete:

  Whether to add zero-count rows for classes absent from a group.

## Value

An image-level summary tibble.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
summarize_images(read_cpce_file(cpc), class_col = "raw_label")
#> # A tibble: 10 × 8
#>    site            transect image_id raw_label     n n_points n_excluded percent
#>    <chr>           <chr>    <chr>    <chr>     <int>    <int>      <int>   <dbl>
#>  1 Hole in the Wa… NA       HIW_158… AA            4      100          0       4
#>  2 Hole in the Wa… NA       HIW_158… CALG         18      100          0      18
#>  3 Hole in the Wa… NA       HIW_158… LOBO          8      100          0       8
#>  4 Hole in the Wa… NA       HIW_158… P             2      100          0       2
#>  5 Hole in the Wa… NA       HIW_158… PEFL          7      100          0       7
#>  6 Hole in the Wa… NA       HIW_158… PEYS          9      100          0       9
#>  7 Hole in the Wa… NA       HIW_158… S            21      100          0      21
#>  8 Hole in the Wa… NA       HIW_158… SPO          27      100          0      27
#>  9 Hole in the Wa… NA       HIW_158… SS            1      100          0       1
#> 10 Hole in the Wa… NA       HIW_158… TURF          3      100          0       3
```
