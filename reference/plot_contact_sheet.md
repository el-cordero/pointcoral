# Make a contact sheet

Shows many photos on one page, in order, with or without their points.

## Usage

``` r
plot_contact_sheet(
  photos,
  file,
  points = NULL,
  columns = 5,
  width = 400,
  label_col = "label",
  colors = NULL
)
```

## Arguments

- photos:

  Folder, paths, a data frame with `image_path` and `image_id`, or a
  project.

- file:

  Image to write (`.jpg` or `.png`).

- points:

  Optional point table to draw.

- columns:

  Photos per row.

- width:

  Width of each photo in pixels.

- label_col:

  Column used to color the points.

- colors:

  Optional named vector of colors for the labels.

## Value

The path of the image.

## Examples

``` r
plot_contact_sheet(
  system.file("extdata", package = "pointcoral"),
  file.path(tempdir(), "sheet.jpg"), columns = 2, width = 300
)
#> [1] "/tmp/RtmpF4o1JP/sheet.jpg"
```
