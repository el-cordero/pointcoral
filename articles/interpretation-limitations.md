# Methods and assumptions

A short reference for what pointcoral calculates and what it assumes.

## Inputs

The `.cpc` reader is tested on the text format of the bundled CPCe 3.6
files.
[`read_cpce_output_raw_tabs()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_output_raw_tabs.md)
reads the `_raw` sheets of CPCe output workbooks. Other tables are read
when they have recognizable label and coordinate columns. Check a new
format against an overlay before you rely on it.

## Coordinates

Positions are scaled from the photo size in the `.cpc` header to the
size of the matched photo, assuming the same orientation and extent.
Pixel positions count from 0. See [Coordinates and quality
control](https://el-cordero.github.io/pointcoral/articles/coordinates-and-qc.md).

## Labels

Raw CPCe codes are always kept. A crosswalk adds full names, categories,
ML classes, IDs, and inclusion flags. The bundled crosswalk is an
example and should be replaced by one built from your own CPCe code
file.

## Percent cover

For one image, cover is the number of points in a class divided by the
number of retained points, times 100. Points are dropped from both when
their label is missing, when the crosswalk sets
`include_in_analysis = FALSE`, or when their class is listed in
`exclude`.

For a transect or site, `percent` is the mean of the image values, with
`sd_percent` and `se_percent` across images. Classes absent from an
image count as zero. `percent_pooled` gives the pooled value, and
`unit = NULL` pools points instead of averaging images.

Transects must be added with
[`add_image_metadata()`](https://el-cordero.github.io/pointcoral/reference/add_image_metadata.md),
because CPCe files do not record them.

## Training data

Splits keep whole images, transects, or sites together. Transect splits
are the default in
[`run_pointcoral()`](https://el-cordero.github.io/pointcoral/reference/run_pointcoral.md)
when transects are known. Patches take the label of their center point.
Sparse masks label small disks around points and leave the rest as
`ignore_index`. Neither is a dense annotation.

## Changes in 0.2.0

Version 0.2.0 changed coordinate scaling, cover denominators, and
transect and site averaging. Results from 0.1.0 should be recomputed
before comparison. See the
[changelog](https://el-cordero.github.io/pointcoral/news/index.md).
