# Group labels into your own categories

Adds a category column that you define. Labels you do not mention keep
their own name, so nothing is grouped unless you ask for it. Run it
again with different groups, or a different `name`, to compare
groupings. The original labels never change.

## Usage

``` r
group_labels(points, groups, label_col = "raw_label", name = "group")
```

## Arguments

- points:

  A point table.

- groups:

  A named list, such as `list(Algae = c("AMP", "HALI"))`, or a data
  frame with `label` and `group` columns.

- label_col:

  Column that holds the labels.

- name:

  Name of the new column.

## Value

`points` with the new column.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
pts <- read_cpce_file(cpc)
pts <- group_labels(pts, list(Sediment = c("S", "R"), Sponge = "SPO"))
#> Not found in raw_label: "R".
summarize_images(pts, class_col = "group")
#> # A tibble: 10 × 8
#>    site             transect image_id    group     n n_points n_excluded percent
#>    <chr>            <chr>    <chr>       <chr> <int>    <int>      <int>   <dbl>
#>  1 Hole in the Wall NA       HIW_158_W_… AA        4      100          0       4
#>  2 Hole in the Wall NA       HIW_158_W_… CALG     18      100          0      18
#>  3 Hole in the Wall NA       HIW_158_W_… LOBO      8      100          0       8
#>  4 Hole in the Wall NA       HIW_158_W_… P         2      100          0       2
#>  5 Hole in the Wall NA       HIW_158_W_… PEFL      7      100          0       7
#>  6 Hole in the Wall NA       HIW_158_W_… PEYS      9      100          0       9
#>  7 Hole in the Wall NA       HIW_158_W_… SS        1      100          0       1
#>  8 Hole in the Wall NA       HIW_158_W_… Sedi…    21      100          0      21
#>  9 Hole in the Wall NA       HIW_158_W_… Spon…    27      100          0      27
#> 10 Hole in the Wall NA       HIW_158_W_… TURF      3      100          0       3
```
