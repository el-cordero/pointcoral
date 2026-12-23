# Calculate diversity

Counts points per class within each group and returns richness and three
common indices. The Shannon index uses the natural logarithm, as CPCe
does.

## Usage

``` r
summarize_diversity(
  points,
  by = c("site", "transect"),
  class_col = "clean_label",
  only = NULL,
  only_col = "major_category"
)
```

## Arguments

- points:

  A point table.

- by:

  Grouping columns.

- class_col:

  Class column. Use species labels for species diversity.

- only:

  Optional classes to keep, for example only corals. Values are matched
  in `only_col`.

- only_col:

  Column that `only` refers to.

## Value

A tibble with `n_points`, `richness`, `shannon`, `evenness` (Shannon
divided by its maximum), and `simpson` (one minus the sum of squared
proportions).

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
summarize_diversity(read_cpce_file(cpc), by = "image_id", class_col = "raw_label")
#> # A tibble: 1 × 6
#>   image_id      n_points richness shannon evenness simpson
#>   <chr>            <int>    <int>   <dbl>    <dbl>   <dbl>
#> 1 HIW_158_W_U-1      100       10    1.95    0.848   0.828
```
