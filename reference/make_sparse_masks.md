# Create sparse semantic segmentation masks from point labels

Writes 8-bit PNG masks where pixels near each point contain that point's
`class_id` and all other pixels are `ignore_index`. These are weak
labels, not dense human-annotated segmentation masks.

## Usage

``` r
make_sparse_masks(
  points,
  image_root,
  out_dir,
  radius = 3,
  ignore_index = 255,
  background_index = NULL,
  class_col = "ml_class",
  class_lookup = NULL
)
```

## Arguments

- points:

  A tidy point table.

- image_root:

  Image root used to match images when needed.

- out_dir:

  Output directory.

- radius:

  Disk radius in pixels around each point.

- ignore_index:

  Pixel value for unlabeled pixels (0 to 255). It must not equal any
  class ID.

- background_index:

  Optional value reserved for a background class in downstream schemas.
  Sparse masks never write it; when supplied it is checked against class
  IDs and recorded in the manifest. The default `NULL` reserves nothing,
  because class IDs from crosswalks usually start at 0.

- class_col:

  Label column used to assign `class_id` values when they are missing.
  Defaults to `ml_class`, with automatic fallback to raw CPCe labels for
  bare workflows without a crosswalk.

- class_lookup:

  Optional fixed class lookup; see
  [`make_ml_points()`](https://el-cordero.github.io/pointcoral/reference/make_ml_points.md).

## Value

A mask manifest tibble.

## Details

Each pixel within `radius` of one or more points takes the class of the
nearest point, so the mask does not depend on row order. The manifest
records `n_conflict_pixels`, the number of pixels within reach of points
with different classes; a large value means `radius` is too big for the
point spacing.

## Examples

``` r
example_dir <- system.file("extdata", package = "pointcoral")
pts <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
out_dir <- file.path(tempdir(), "pointcoral-masks-example")
make_sparse_masks(
  pts[1:3, ],
  image_root = example_dir,
  out_dir = out_dir,
  radius = 2,
  class_col = "raw_label"
)
#> # A tibble: 1 × 11
#>   image_path                image_id mask_path image_width image_height n_points
#>   <chr>                     <chr>    <chr>           <int>        <int>    <int>
#> 1 /home/runner/work/_temp/… HIW_158… /tmp/Rtm…         900          566        3
#> # ℹ 5 more variables: n_conflict_pixels <int>, radius <dbl>,
#> #   ignore_index <int>, background_index <int>, split <chr>
```
