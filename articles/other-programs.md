# Points from other programs

| Program | What to import |
|:---|:---|
| CPCe | The `.cpc` files. The Excel workbooks also work, but hold labels without positions |
| CoralNet | The annotations CSV |
| Any other | A CSV, TSV, or Excel table with one row per point |

## Any table

Say which column holds the photo name, the position, and the label.

``` r

photos <- system.file("extdata", package = "pointcoral")

f <- tempfile(fileext = ".csv")
write.csv(data.frame(
  File = "HIW_158_W_U-1.jpg",
  PosX = c(120, 455, 780), PosY = c(80, 300, 510),
  Taxon = c("Sponge", "Sand", "Agaricia")
), f, row.names = FALSE)

points <- import_points(
  f,
  columns = c(photo = "File", x = "PosX", y = "PosY", label = "Taxon"),
  photos = photos
)
points[c("image_id", "point_id", "x_px", "y_px", "raw_label")]
#> # A tibble: 3 × 5
#>   image_id      point_id  x_px  y_px raw_label
#>   <chr>            <int> <int> <int> <chr>    
#> 1 HIW_158_W_U-1        1   120    80 Sponge   
#> 2 HIW_158_W_U-1        2   455   300 Sand     
#> 3 HIW_158_W_U-1        3   780   510 Agaricia
```

[`add_points()`](https://el-cordero.github.io/pointcoral/reference/add_points.md)
takes the same arguments and puts the points into a project.

Two settings matter for some programs.

- `units = "fraction"` when positions run from 0 to 1 across the photo.
- `first_pixel = 1` when the program counts pixels from 1. pointcoral
  warns you if the numbers only make sense that way.

Look at a few overlays after the first import from a new program. If
points sit one pixel or one photo width off, one of these settings is
wrong.

## Photos that were renamed

Photos are matched by name. When a photo was renamed after it was
labeled in CPCe, pointcoral still recognizes it if it lies in the same
folder and is the only one with exactly the size stored in the `.cpc`
file. Otherwise use
[`link_photo()`](https://el-cordero.github.io/pointcoral/reference/link_photo.md).

## Repeated files

If two files hold the same points for one photo, the points are counted
once and you get a warning. This usually means that a file was saved
again under the name of the next photo, so check whether that photo has
labels of its own.
