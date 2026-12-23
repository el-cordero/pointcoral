# Outline and measure features on project photos

`add_measurement()` saves a line or an outline that you drew on a photo.
`update_measurement()` changes one, and `remove_measurement()` deletes
it. Everything is kept in `3_points/measurements.csv` and written with
the results.

## Usage

``` r
set_photo_scale(project, image_id, px_per_cm)

add_measurement(
  project,
  image_id,
  kind = c("length", "area"),
  x,
  y,
  name = NA_character_,
  label = NA_character_
)

update_measurement(
  project,
  measure_id,
  x = NULL,
  y = NULL,
  name = NULL,
  label = NULL
)

remove_measurement(project, measure_id)
```

## Arguments

- project:

  A project.

- image_id:

  Photo. `set_photo_scale()` accepts several.

- px_per_cm:

  Scale in pixels per centimeter; see
  [`photo_scale()`](https://el-cordero.github.io/pointcoral/reference/photo_scale.md).
  Use `NA` to remove a scale.

- kind:

  `"length"` or `"area"`.

- x, y:

  Pixel positions of the corners.

- name:

  Your own name for it, such as a colony number.

- label:

  Label of what was outlined, such as a species code.

- measure_id:

  Number of the measurement.

## Value

The project.

## Details

You do not need a scale to draw. Without one, the results say that no
scale was set and give the size in pixels, and for areas also as a share
of the photo. When you set a scale later with `set_photo_scale()`, the
lengths and areas already on those photos are filled in.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Measure_Example"))
project <- add_photos(project, system.file("extdata", package = "pointcoral"))
project <- add_measurement(
  project, "H_211_E_U-1", "area",
  x = c(100, 340, 340, 100), y = c(80, 80, 200, 200), name = "Colony 1"
)
project$measurements[c("name", "value", "percent_of_photo")]
#> # A tibble: 1 × 3
#>   name     value percent_of_photo
#>   <chr>    <dbl>            <dbl>
#> 1 Colony 1    NA             5.61

# The area is filled in once the photo has a scale.
project <- set_photo_scale(project, "H_211_E_U-1", px_per_cm = 12)
project$measurements[c("name", "value", "unit")]
#> # A tibble: 1 × 3
#>   name     value unit 
#>   <chr>    <dbl> <chr>
#> 1 Colony 1   200 cm2  
```
