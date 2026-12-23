# Arrange photos along a transect

Lays photos side by side in order, as a strip. With `match = TRUE`,
pointcoral also compares each photo with the next one and overlaps them
where it finds a clear match. It would rather miss a match than make a
wrong one, so many neighbors stay edge to edge. You can change `x` and
`y` yourself, or drag photos in pointcoralstudio.

## Usage

``` r
arrange_strip(photos, height = 600, match = FALSE)
```

## Arguments

- photos:

  Folder, paths, a data frame with `image_path` and `image_id`, or a
  project. Photos are used in the order given.

- height:

  Height of each photo in the strip, in pixels.

- match:

  Whether to look for overlap between neighbors.

## Value

A tibble with one row per photo: `x`, `y`, `width`, `height` in strip
pixels, and `placed_by` (`"edge"` or `"match"`).

## Details

A strip is a picture of the transect, not a map. Photos are moved but
not warped, so features will not line up perfectly where the reef has
relief.

## Examples

``` r
strip <- arrange_strip(system.file("extdata", package = "pointcoral"), height = 200)
strip[c("image_id", "x", "y", "width", "height")]
#> # A tibble: 2 × 5
#>   image_id          x     y width height
#>   <chr>         <int> <int> <int>  <int>
#> 1 H_211_E_U-1       0     0   316    200
#> 2 HIW_158_W_U-1   316     0   318    200
```
