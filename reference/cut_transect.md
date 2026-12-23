# Cut a transect image into quadrats

Cuts one long image, such as a photo mosaic, into equal quadrats that
are ready for labeling. Give either the number of quadrats or their
width.

## Usage

``` r
cut_transect(
  image,
  out_dir,
  quadrats = NULL,
  width = NULL,
  gap = 0,
  px_per_cm = NULL,
  prefix = NULL,
  min_filled = 0.5,
  trim = TRUE
)
```

## Arguments

- image:

  Path to the long image.

- out_dir:

  Folder for the quadrats.

- quadrats:

  Number of quadrats.

- width:

  Width of each quadrat. In centimeters when `px_per_cm` is given,
  otherwise in pixels.

- gap:

  Space to skip between quadrats, in the same unit as `width`.

- px_per_cm:

  Scale of the image; see
  [`photo_scale()`](https://el-cordero.github.io/pointcoral/reference/photo_scale.md).

- prefix:

  Start of each file name. Defaults to the image name.

- min_filled:

  Skip quadrats with less than this share of real image. Mosaics often
  have plain black or white around the photos.

- trim:

  Whether to trim empty background along the sides of the transect
  first.

## Value

A tibble with `quadrat`, `image_path`, the position in the image in
pixels (`left` and `right` along it, `top` and `bottom` across it),
`start_cm` when the scale is known, `filled`, and `saved`. The same
table is saved as `quadrat_list.csv`.

## Examples

``` r
img <- system.file("extdata", "H_211_E_U-1.jpg", package = "pointcoral")
cut_transect(img, file.path(tempdir(), "quadrats"), quadrats = 3)
#> # A tibble: 3 × 9
#>   quadrat image_path               left right   top bottom start_cm filled saved
#>     <int> <chr>                   <int> <int> <int>  <int>    <dbl>  <dbl> <lgl>
#> 1       1 /tmp/RtmpNR4g2p/quadra…     0   300     0    570       NA      1 TRUE 
#> 2       2 /tmp/RtmpNR4g2p/quadra…   300   600     0    570       NA      1 TRUE 
#> 3       3 /tmp/RtmpNR4g2p/quadra…   600   900     0    570       NA      1 TRUE 
```
