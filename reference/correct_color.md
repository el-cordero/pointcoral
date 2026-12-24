# Correct the color of underwater photos

Water removes red light first, which leaves photos blue or green. This
stretches each color channel to the range it should cover. It makes
photos easier to label. It does not recover true colors, so do not
measure color from the result.

## Usage

``` r
correct_color(photos, out_dir, strength = 1)
```

## Arguments

- photos:

  Folder of photos, or paths.

- out_dir:

  Folder for the corrected copies.

- strength:

  From 0 (no change) to 1 (full correction).

## Value

Paths of the corrected copies.

## Details

Corrected photos are always saved as copies. The size is unchanged, so
points still line up.

## Examples

``` r
photo <- system.file("extdata", "H_211_E_U-1.jpg", package = "pointcoral")
correct_color(photo, file.path(tempdir(), "corrected"), strength = 0.8)
#> [1] "/tmp/RtmpF4o1JP/corrected/H_211_E_U-1_corrected.jpg"
```
