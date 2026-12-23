# Read a label list

Reads the list of codes used to label points, with their full names and
categories. It accepts a CPCe code file (`.txt`) or any CSV, TSV, or
Excel table with a code column and, optionally, name and category
columns.

## Usage

``` r
read_label_list(path)
```

## Arguments

- path:

  Path to the label list.

## Value

A tibble with `label` (the code), `name`, `group`, `color`, and
`include`. Tape, wand, and shadow codes have `include = FALSE`, so they
are left out of percent cover. Notes from a CPCe code file, such as
disease codes, are in the `"notes"` attribute.

## Details

Every code gets one row. When a list places the same code in more than
one category, pointcoral does not choose between them. The code keeps a
category of its own, named after the label, and you can group it later
with
[`group_labels()`](https://el-cordero.github.io/pointcoral/reference/group_labels.md)
or
[`set_groups()`](https://el-cordero.github.io/pointcoral/reference/set_labels.md).

## Examples

``` r
codes <- tempfile(fileext = ".txt")
writeLines(c(
  "2", '"C","Coral"', '"TWS","Tape, wand, shadow"',
  '"AA","Agaricia agaricites","C"', '"TAPE","Tape","TWS"',
  "NOTES,NOTES,NOTES", '"BL","Bleached coral point","NA"'
), codes)
read_label_list(codes)
#> # A tibble: 2 × 5
#>   label name                group              color   include
#>   <chr> <chr>               <chr>              <chr>   <lgl>  
#> 1 AA    Agaricia agaricites Coral              #E4572E TRUE   
#> 2 TAPE  Tape                Tape, wand, shadow #2E86AB FALSE  
```
