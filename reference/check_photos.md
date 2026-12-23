# Check photos before labeling

Looks for photos that are dark, blurry, or repeated. The checks are
simple and only point out photos to look at. Nothing is removed.

## Usage

``` r
check_photos(photos, similar = 0.8)
```

## Arguments

- photos:

  Folder of photos, or the paths of individual photos.

- similar:

  How alike two photos must be to be reported, from 0 to 1.

## Value

A tibble with one row per photo: `brightness` (0 to 100), `sharpness`,
`similar_to`, `similarity`, and `check`, which is empty when nothing
stands out.

## Details

Sharpness is compared with the other photos in the set, because it
depends on the camera and the reef. Repeats are found by comparing small
gray copies of the photos, allowing for a slight shift, so two shots of
the same spot are reported even when the files differ.

## Examples

``` r
check_photos(system.file("extdata", package = "pointcoral"))
#> # A tibble: 2 × 7
#>   photo             path        brightness sharpness similar_to similarity check
#>   <chr>             <chr>            <dbl>     <dbl> <chr>           <dbl> <chr>
#> 1 H_211_E_U-1.jpg   /home/runn…       48.3      128. NA                 NA ""   
#> 2 HIW_158_W_U-1.jpg /home/runn…       33.8      104. NA                 NA ""   
```
