# Export YOLO-style classification patches

Extracts point-centered patches into split/class folders and writes a
patch manifest.

## Usage

``` r
export_yolo_classification(
  points,
  image_root,
  out_dir,
  patch_size = 224,
  class_col = "ml_class",
  class_lookup = NULL
)
```

## Arguments

- points:

  A tidy point table.

- image_root:

  Image root.

- out_dir:

  Output directory.

- patch_size:

  Patch size in pixels.

- class_col:

  Class column used for folder names.

- class_lookup:

  Optional fixed class lookup; see
  [`make_ml_points()`](https://el-cordero.github.io/pointcoral/reference/make_ml_points.md).

## Value

A patch manifest tibble.

## Examples

``` r
example_dir <- system.file("extdata", package = "pointcoral")
pts <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
export_yolo_classification(
  pts[20:25, ],
  image_root = example_dir,
  out_dir = file.path(tempdir(), "pointcoral-yolo-example"),
  patch_size = 64
)
#> # A tibble: 6 × 10
#>   patch_path       image_path image_id point_id  x_px  y_px label class_id split
#>   <chr>            <chr>      <chr>       <int> <int> <int> <chr>    <int> <chr>
#> 1 /tmp/RtmpwPwK9N… /home/run… HIW_158…       20   167   516 PEFL         1 unsp…
#> 2 /tmp/RtmpwPwK9N… /home/run… HIW_158…       21   261    35 SPO          3 unsp…
#> 3 /tmp/RtmpwPwK9N… /home/run… HIW_158…       22   259    89 CALG         0 unsp…
#> 4 /tmp/RtmpwPwK9N… /home/run… HIW_158…       23   214   150 PEYS         2 unsp…
#> 5 /tmp/RtmpwPwK9N… /home/run… HIW_158…       24   205   195 SPO          3 unsp…
#> 6 /tmp/RtmpwPwK9N… /home/run… HIW_158…       25   217   273 CALG         0 unsp…
#> # ℹ 1 more variable: patch_size <int>
```
