# Make a class lookup table

Produces a one-to-one table of class labels and integer IDs from point
data. Existing IDs in `id_col` (usually from a crosswalk) are kept when
they form a consistent mapping for `class_col`; labels without an ID get
new IDs after the largest existing one, in sorted label order. When
there are no usable IDs, IDs are assigned in sorted label order starting
at 0.

## Usage

``` r
make_class_lookup(points, class_col = "ml_class", id_col = "class_id")
```

## Arguments

- points:

  A tidy point table.

- class_col:

  Column containing class labels.

- id_col:

  Column containing integer class IDs.

## Value

A tibble with `label` and `class_id`, one row per label.

## Details

IDs assigned from the data depend on which labels happen to be present.
For models trained on more than one dataset, write the lookup once (for
example with
[`write_ml_points_csv()`](https://el-cordero.github.io/pointcoral/reference/write_ml_points_csv.md))
and pass it back through the `class_lookup` argument of
[`make_ml_points()`](https://el-cordero.github.io/pointcoral/reference/make_ml_points.md),
[`make_sparse_masks()`](https://el-cordero.github.io/pointcoral/reference/make_sparse_masks.md),
[`extract_point_patches()`](https://el-cordero.github.io/pointcoral/reference/extract_point_patches.md),
or
[`write_pointcoral_dataset()`](https://el-cordero.github.io/pointcoral/reference/write_pointcoral_dataset.md)
so every export uses the same IDs.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
xwalk <- system.file(
  "extdata", "pointcoral_example_crosswalk.csv",
  package = "pointcoral"
)
pts <- standardize_labels(read_cpce_file(cpc), read_label_crosswalk(xwalk))
make_class_lookup(pts, class_col = "ml_class")
#> # A tibble: 6 × 2
#>   label                        class_id
#>   <chr>                           <int>
#> 1 CORAL (C)                           0
#> 2 SPONGES (S)                         2
#> 3 MACROALGAE (MA)                     4
#> 4 PEYSSONNELIACEAE                    5
#> 5 CORALLINE ALGAE (CA)                7
#> 6 SAND, PAVEMENT, RUBBLE (SPR)        8
```
