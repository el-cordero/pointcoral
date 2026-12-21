# Coordinates and quality control

``` r

library(pointcoral)
example_dir <- system.file("extdata", package = "pointcoral")
```

## How CPCe stores positions

A `.cpc` file records each point in CPCe units, 15 per pixel of the
photo that was annotated. The header gives the size of the whole photo
in the same units, and the next four lines give the annotation border.

``` r

hiw <- read_cpce_file(file.path(example_dir, "HIW_158_W_U-1.cpc"))
unique(hiw[c(
  "cpce_header_width", "cpce_header_height", "roi_x_max", "roi_y_max",
  "image_width", "image_height"
)])
#> # A tibble: 1 × 6
#>   cpce_header_width cpce_header_height roi_x_max roi_y_max image_width
#>               <dbl>              <dbl>     <dbl>     <dbl>       <int>
#> 1             45600              28680    45582.    28659.         900
#> # ℹ 1 more variable: image_height <int>
```

pointcoral divides each position by the header size and multiplies by
the size of the photo it finds. A resized copy of the photo therefore
still lines up. The border is only used to flag points that fall outside
it (`inside_roi`).

Versions before 0.2.0 scaled by the border. Use `scale_by = "roi"` only
to reproduce old results.

## Pixel positions

`x_px` and `y_px` count from 0 at the top left corner, the same
convention as CoralNet and most Python libraries. Valid values run from
0 to width minus 1 and from 0 to height minus 1.

``` r

convert_cpce_coords(
  data.frame(cpce_x = c(0, 50, 100), cpce_y = c(0, 25, 50)),
  cpce_width = 100, cpce_height = 50, image_width = 1000, image_height = 500
)
#> # A tibble: 3 × 8
#>   cpce_x cpce_y cpce_width cpce_height image_width image_height  x_px  y_px
#>    <dbl>  <dbl>      <dbl>       <dbl>       <int>        <int> <int> <int>
#> 1      0      0        100          50        1000          500     0     0
#> 2     50     25        100          50        1000          500   500   250
#> 3    100     50        100          50        1000          500   999   499
```

Add 1 when you index an R matrix with them.

## Matching photos

[`match_images()`](https://el-cordero.github.io/pointcoral/reference/match_images.md)
and `read_cpce_folder(image_root = ...)` find photos by file name, so
old Windows paths stored in the `.cpc` files do not matter. Two photos
with the same file name in different folders are ambiguous. pointcoral
warns and uses the first one, so rename them before analysis.

## Validation

``` r

points <- read_cpce_folder(example_dir, image_root = example_dir, recursive = FALSE)
validate_points(points)
#> # A tibble: 1 × 4
#>   check            severity     n details                                       
#>   <chr>            <chr>    <int> <chr>                                         
#> 1 missing_transect info         2 No transect recorded; add it with add_image_m…
```

[`validate_points()`](https://el-cordero.github.io/pointcoral/reference/validate_points.md)
reports

- missing labels, coordinates, photos, or photo sizes
- repeated point numbers within a photo
- points outside the photo or outside the CPCe border
- photos whose shape differs from the CPCe header by more than 1
  percent, which usually means a cropped, rotated, or wrong photo
- missing site or transect information

It only reports problems. Nothing is removed.

## Overlays

``` r

one <- points[points$image_id == "HIW_158_W_U-1", ]
plot_points_on_image(
  one$image_path[1], one,
  label_col = "raw_label", point_size = 6
)
```

![Photoquadrat with numbered CPCe points and their labels drawn on
top.](coordinates-and-qc_files/figure-html/overlay-1.png)

Check points near each edge and a few points on features you can
identify. If the whole pattern is shifted, stretched, or mirrored, the
photo or the coordinate space is wrong.
