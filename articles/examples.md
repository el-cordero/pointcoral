# Gallery

Outputs made from the two example photos. The code for each is shown
below it.

## Quality control overlay

![Photoquadrat with numbered CPCe points and their
labels.](../reference/figures/sample-qc-overlay.jpg)

``` r

write_qc_overlays(points, image_root = example_dir, out_dir = "qc", label_col = "raw_label")
```

## Percent cover

![Bar chart of mean cover by major category for the two example
photos.](../reference/figures/sample-cover-summary.png)

``` r

summarize_points(points, by = character(), class_col = "major_category")[
  c("major_category", "n", "percent", "se_percent")
]
#> # A tibble: 6 × 4
#>   major_category                   n percent se_percent
#>   <chr>                        <int>   <dbl>      <dbl>
#> 1 CORAL (C)                       10     5          0  
#> 2 CORALLINE ALGAE (CA)            31    15.5        2.5
#> 3 MACROALGAE (MA)                 18     9          2  
#> 4 PEYSSONNELIACEAE                23    11.5        4.5
#> 5 SAND, PAVEMENT, RUBBLE (SPR)    74    37         14  
#> 6 SPONGES (S)                     44    22          5
```

## Point patches

![Twelve square crops centered on CPCe
points.](../reference/figures/sample-patch-contact-sheet.jpg)

``` r

extract_point_patches(points, image_root = example_dir, out_dir = "patches", patch_size = 224, edge = "pad")
```

## Sparse masks

![Colored disks at each CPCe point on a pale
background.](../reference/figures/sample-sparse-mask-preview.png)

``` r

make_sparse_masks(points, image_root = example_dir, out_dir = "masks", radius = 18)
```

## CPCe output workbooks

``` r

read_cpce_output_raw_tabs(file.path(example_dir, "pointcoral_example_cpce_output_raw_tabs.xlsx"))[
  c("image_name", "point_index", "raw_data", "major_category")
]
#> # A tibble: 7 × 4
#>   image_name point_index raw_data major_category              
#>   <chr>            <int> <chr>    <chr>                       
#> 1 Sample_A             1 SPO      SPONGES (S)                 
#> 2 Sample_A             2 PEYS     PEYSSONNELIACEAE            
#> 3 Sample_A             3 S        SAND, PAVEMENT, RUBBLE (SPR)
#> 4 Sample_A             4 CALG     CORALLINE ALGAE (CA)        
#> 5 Sample_B             1 LOBO     MACROALGAE (MA)             
#> 6 Sample_B             2 SS       CORAL (C)                   
#> 7 Sample_B             3 P        SAND, PAVEMENT, RUBBLE (SPR)
```
