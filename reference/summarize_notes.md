# Summarize notes such as disease and bleaching

Many programs let experts attach a condition to a point. This reports
how often each condition occurs within each class, for example the
percent of coral points with a disease.

## Usage

``` r
summarize_notes(
  points,
  by = c("site", "transect"),
  class_col = "major_category",
  note_col = "note"
)
```

## Arguments

- points:

  A point table.

- by:

  Grouping columns.

- class_col:

  Class column.

- note_col:

  Column with the notes.

## Value

A tibble with `n` (points with the note), `n_class` (all points of that
class), and `percent_of_class`.

## Examples

``` r
pts <- data.frame(
  image_id = "a", label = c("Coral", "Coral", "Sand"),
  note = c("Bleached", NA, NA)
)
summarize_notes(pts, class_col = "label")
#> # A tibble: 1 × 5
#>   label note         n n_class percent_of_class
#>   <chr> <chr>    <int>   <int>            <dbl>
#> 1 Coral Bleached     1       2               50
```
