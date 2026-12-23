# Place new points on photos

Places points for labeling from scratch. The four layouts are the ones
CPCe offers. The seed is saved in the project settings so the same
layout can be made again.

## Usage

``` r
place_points(
  project,
  n = 50,
  layout = c("random", "stratified", "grid", "square"),
  rows = 5,
  columns = 5,
  margin = 0,
  image_id = NULL,
  seed = 1
)
```

## Arguments

- project:

  A project.

- n:

  Points per photo. For `"stratified"`, points per cell.

- layout:

  `"random"`, `"stratified"` (random within each cell of a grid),
  `"grid"` (fills the area evenly), or `"square"` (equal spacing both
  ways).

- rows, columns:

  Grid size for `"stratified"` and `"grid"`. For `"square"`, only
  `columns` is used.

- margin:

  Share of the photo to leave empty along each edge, from 0 to 0.45.

- image_id:

  Photos to use. Defaults to all photos without points.

- seed:

  Random seed.

## Value

The project.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Place_Example"))
project <- add_photos(project, system.file("extdata", package = "pointcoral"))
project <- place_points(project, n = 2, layout = "stratified", rows = 3, columns = 4)
project
#> Place_Example
#> /tmp/RtmpNR4g2p/Place_Example
#> • 2 photos, 0 reviewed
#> • 48 points, 48 without a label, 0 flagged
#> • 0 labels, 0 edits
```
