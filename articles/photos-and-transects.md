# Photos and transects

## Contact sheet

``` r

example_dir <- system.file("extdata", package = "pointcoral")
points <- read_cpce_folder(example_dir, image_root = example_dir, recursive = FALSE)

sheet <- plot_contact_sheet(
  example_dir, "sheet.jpg",
  points = points, label_col = "raw_label", columns = 2, width = 450
)
```

![Two photoquadrats side by side with their points.](sheet.jpg)

## Transect strip with overlap

The package has no overlapping photos, so this example cuts one photo
into three that overlap.

``` r

whole <- magick::image_read(file.path(example_dir, "H_211_E_U-1.jpg"))
folder <- file.path(tempdir(), "overlap")
dir.create(folder, showWarnings = FALSE)
for (i in 1:3) {
  part <- magick::image_crop(whole, sprintf("420x480+%d+%d", c(0, 235, 470)[i], c(0, 30, 10)[i]))
  magick::image_write(magick::image_repage(part), file.path(folder, sprintf("Quadrat %d.jpg", i)))
}

strip <- arrange_strip(folder, height = 480, match = TRUE)
strip[c("image_id", "x", "y", "placed_by")]
#> # A tibble: 3 × 4
#>   image_id      x     y placed_by
#>   <chr>     <int> <int> <chr>    
#> 1 Quadrat 1     0     0 edge     
#> 2 Quadrat 2   235    29 match    
#> 3 Quadrat 3   470    10 match
draw_strip(strip, "strip.jpg")
#> [1] "strip.jpg"
```

![Three overlapping photos lined up as one strip.](strip.jpg)

The second photo was cut 235 pixels to the right and 30 down, and that
is where it was placed.

Real transects are harder. Reefs are not flat, light changes, and divers
do not swim in a straight line, so pointcoral only joins neighbors when
it is sure and leaves the rest edge to edge. Drag those in
[pointcoralstudio](https://el-cordero.github.io/pointcoral/articles/studio.md),
or change `x` and `y` in the layout. The strip is a picture of the
transect, not a map to measure on.

![Lining up photos in pointcoralstudio.](figures/lining-up.jpg)

Lining up photos in pointcoralstudio.

## Points counted twice

Where photos overlap, the same reef is counted twice.
[`locate_on_strip()`](https://el-cordero.github.io/pointcoral/reference/draw_strip.md)
marks those points so that you can leave them out.

``` r

on_strip <- locate_on_strip(strip, points)
once <- on_strip[!on_strip$repeated, ]
```

## Cut a transect into quadrats

If you have one long image, such as a photo mosaic, cut it into quadrats
and label those. Empty background is trimmed, and quadrats that are
mostly empty are skipped.

``` r

quadrats <- cut_transect("strip.jpg", file.path(tempdir(), "quadrats"), quadrats = 4)
quadrats[c("quadrat", "left", "right", "filled", "saved")]
#> # A tibble: 4 × 5
#>   quadrat  left right filled saved
#>     <int> <int> <int>  <dbl> <lgl>
#> 1       1     0   222   1    TRUE 
#> 2       2   222   444   0.99 TRUE 
#> 3       3   445   667   0.99 TRUE 
#> 4       4   667   889   1    TRUE
```

With a known scale, give the width in centimeters instead, for example
`width = 70, px_per_cm = 14`. Then place points on them.

``` r

project <- add_photos(project, "quadrats")
project <- place_points(project, n = 100, layout = "random")
```

## Plan quadrats before the dive

``` r

plan_quadrats(length_m = 10, quadrats = 5, width_m = 0.7, transects = c("East", "West"))
#> # A tibble: 10 × 4
#>    transect quadrat start_m end_m
#>    <chr>      <int>   <dbl> <dbl>
#>  1 East           1    0.34  1.04
#>  2 East           2    2.34  3.04
#>  3 East           3    4.34  5.04
#>  4 East           4    6.34  7.04
#>  5 East           5    8.34  9.04
#>  6 West           1    0.48  1.18
#>  7 West           2    2.48  3.18
#>  8 West           3    4.48  5.18
#>  9 West           4    6.48  7.18
#> 10 West           5    8.48  9.18
```

Use `file = "field_sheet.html"` for a page to print.

## Color

[`correct_color()`](https://el-cordero.github.io/pointcoral/reference/correct_color.md)
saves copies with the blue and green cast reduced. The size stays the
same, so points still line up. It makes photos easier to label, but it
does not recover true colors.

``` r

fixed <- correct_color(file.path(example_dir, "H_211_E_U-1.jpg"), "corrected")
```

![The same photo before and after color correction.](color.jpg)

## Check photos

[`check_photos()`](https://el-cordero.github.io/pointcoral/reference/check_photos.md)
points out photos that are dark, blurry, damaged, or that look like
another photo in the set.

``` r

check_photos(example_dir)[c("photo", "brightness", "sharpness", "check")]
#> # A tibble: 2 × 4
#>   photo             brightness sharpness check
#>   <chr>                  <dbl>     <dbl> <chr>
#> 1 H_211_E_U-1.jpg         48.3      128. ""   
#> 2 HIW_158_W_U-1.jpg       33.8      104. ""
```

## Measure

``` r

scale <- photo_scale(x = c(40, 860), y = c(30, 32), cm = 70)
measure_area(x = c(478, 620, 630, 560, 448), y = c(90, 110, 215, 300, 200), scale)
#> [1] 188.3763
```

Areas are of the flat image. They hold for features at the same distance
from the camera as the object that set the scale.

To keep outlines with a project, draw them in
[pointcoralstudio](https://el-cordero.github.io/pointcoral/articles/studio.md)
or use
[`add_measurement()`](https://el-cordero.github.io/pointcoral/reference/set_photo_scale.md).
They need no scale. Until one is set, they are reported as a share of
the photo.
