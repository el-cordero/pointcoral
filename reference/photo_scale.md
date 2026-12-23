# Set the scale of a photo and measure on it

`photo_scale()` turns a known length, such as the side of the quadrat
frame, into pixels per centimeter. `measure_length()` and
`measure_area()` use that scale. In pointcoralstudio you do all three by
clicking on the photo.

## Usage

``` r
photo_scale(x, y, cm)

measure_length(x, y, px_per_cm)

measure_area(x, y, px_per_cm)
```

## Arguments

- x, y:

  Pixel positions. Two points for `photo_scale()`, the corners along a
  path for `measure_length()`, or the outline for `measure_area()`.

- cm:

  Real distance between the two points, in centimeters.

- px_per_cm:

  Scale of the photo.

## Value

Pixels per centimeter, centimeters, or square centimeters.

## Details

Measurements are of the flat image. They are accurate for features at
the same distance from the camera as the object used to set the scale.

## Examples

``` r
scale <- photo_scale(x = c(100, 1100), y = c(50, 50), cm = 50)
measure_length(c(0, 200), c(0, 0), scale)
#> [1] 10
measure_area(c(0, 200, 200, 0), c(0, 0, 100, 100), scale)
#> [1] 50
```
