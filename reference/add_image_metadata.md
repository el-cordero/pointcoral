# Add site, transect, and other image metadata

CPCe files do not record sampling structure, so `pointcoral` cannot know
which images belong to the same transect or site. Use this function to
add that structure from a lookup table, from a regular expression
applied to the image ID, or from your own function. Transect- and
site-level summaries and leakage-aware splits depend on these columns
being correct.

## Usage

``` r
add_image_metadata(
  points,
  metadata = NULL,
  pattern = NULL,
  fields = NULL,
  fn = NULL,
  by = c("image_id", "image_file")
)
```

## Arguments

- points:

  A pointcoral point table.

- metadata:

  Optional data frame, or path to a CSV/TSV/XLS/XLSX file, with one row
  per image. It must contain the `by` column plus any metadata columns
  (for example `site`, `transect`, `depth_m`, `survey_date`,
  `reviewer`).

- pattern:

  Optional regular expression with capture groups, applied to the `by`
  column.

- fields:

  Names for the capture groups in `pattern`. Use `NA` to skip a group.

- fn:

  Optional function that takes a character vector of `by` values and
  returns a data frame with one row per value.

- by:

  Column used to match metadata rows; `"image_id"` (default) or
  `"image_file"`.

## Value

`points` with metadata columns added or replaced.

## Details

Values supplied here replace values already in `points` for the same
columns (for example, a `site` guessed from an old CPCe image path).
When several sources are given they are applied in the order `pattern`,
`fn`, `metadata`, so a lookup table has the final say.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
pts <- read_cpce_file(cpc)

# From the image name: "HIW_158_W_U-1" -> transect "HIW_158_W_U", frame "1"
pts <- add_image_metadata(
  pts,
  pattern = "^(.*)-([0-9]+)$",
  fields = c("transect", "frame")
)
unique(pts[c("image_id", "site", "transect", "frame")])
#> # A tibble: 1 × 4
#>   image_id      site             transect    frame
#>   <chr>         <chr>            <chr>       <chr>
#> 1 HIW_158_W_U-1 Hole in the Wall HIW_158_W_U 1    

# From a lookup table
meta <- data.frame(image_id = "HIW_158_W_U-1", site = "Hole in the Wall")
add_image_metadata(pts, metadata = meta)$site[1]
#> [1] "Hole in the Wall"
```
