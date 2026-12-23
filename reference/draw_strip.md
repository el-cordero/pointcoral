# Draw a strip and find points on it

`draw_strip()` writes the strip as one image. `locate_on_strip()` gives
the strip position of every point and shows which points fall where two
photos overlap. Overlapping reef is counted twice, so consider dropping
the points with `repeated = TRUE` before you calculate cover.

## Usage

``` r
draw_strip(
  strip,
  file,
  points = NULL,
  label_col = "label",
  colors = NULL,
  background = "white"
)

locate_on_strip(strip, points)
```

## Arguments

- strip:

  A layout from
  [`arrange_strip()`](https://el-cordero.github.io/pointcoral/reference/arrange_strip.md).

- file:

  Image to write (`.jpg` or `.png`).

- points:

  Optional point table.

- label_col:

  Column used to color the points.

- colors:

  Optional named vector of colors for the labels.

- background:

  Color behind the photos.

## Value

`draw_strip()` returns the path. `locate_on_strip()` returns `points`
with `strip_x`, `strip_y`, and `repeated`. A point is repeated when an
earlier photo in the strip already covers its position. The share of the
strip covered more than once is in the `"overlap_percent"` attribute.

## Examples

``` r
ex <- system.file("extdata", package = "pointcoral")
strip <- arrange_strip(ex, height = 200)
draw_strip(strip, file.path(tempdir(), "strip.jpg"))
#> [1] "/tmp/RtmpNR4g2p/strip.jpg"
pts <- locate_on_strip(strip, read_cpce_folder(ex, image_root = ex, recursive = FALSE))
table(pts$repeated)
#> 
#> FALSE 
#>   200 
```
