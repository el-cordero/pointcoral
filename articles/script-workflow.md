# CPCe files in a script

This is the script version of the analysis, without a project folder. It
uses the two CPCe files and photos that come with the package. For most
studies a
[project](https://el-cordero.github.io/pointcoral/articles/pointcoral-workflow.md)
is easier to keep track of.

``` r

library(pointcoral)
example_dir <- system.file("extdata", package = "pointcoral")
```

## 1. Import

[`read_cpce_folder()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_folder.md)
reads every `.cpc` file in a folder. With `image_root` it also finds
each photo by file name and converts CPCe coordinates to pixels.

``` r

points_raw <- read_cpce_folder(
  example_dir,
  image_root = example_dir,
  recursive = FALSE
)
nrow(points_raw)
#> [1] 200

knitr::kable(head(points_raw[c(
  "image_id", "site", "depth_m", "point_id", "cpce_x", "cpce_y", "x_px", "y_px", "raw_label"
)], 5))
```

| image_id | site | depth_m | point_id | cpce_x | cpce_y | x_px | y_px | raw_label |
|:---|:---|---:|---:|---:|---:|---:|---:|:---|
| HIW_158_W_U-1 | Hole in the Wall | 48 | 1 | 982 | 567 | 19 | 11 | SPO |
| HIW_158_W_U-1 | Hole in the Wall | 48 | 2 | 351 | 5422 | 6 | 107 | S |
| HIW_158_W_U-1 | Hole in the Wall | 48 | 3 | 1336 | 8356 | 26 | 164 | CALG |
| HIW_158_W_U-1 | Hole in the Wall | 48 | 4 | 3497 | 10228 | 69 | 201 | SPO |
| HIW_158_W_U-1 | Hole in the Wall | 48 | 5 | 1292 | 12293 | 25 | 242 | SPO |

Site and depth come from the folder names stored in the old CPCe image
paths (`.../Hole in the Wall/48 meters/...`). Pixel positions count from
0 at the top left corner of the photo.

## 2. Add sampling structure

CPCe files do not record which transect a photo belongs to. Add it from
the file names, or from a table with one row per image.

``` r

points_raw <- add_image_metadata(
  points_raw,
  pattern = "^(.*)-([0-9]+)$",
  fields = c("transect", "frame")
)
unique(points_raw[c("image_id", "site", "transect")])
#> # A tibble: 2 × 3
#>   image_id      site             transect   
#>   <chr>         <chr>            <chr>      
#> 1 HIW_158_W_U-1 Hole in the Wall HIW_158_W_U
#> 2 H_211_E_U-1   Hoyo Terrace     H_211_E_U
```

A table works the same way.

``` r

points_raw <- add_image_metadata(points_raw, metadata = "image_metadata.csv")
```

## 3. Check the points

``` r

validate_points(points_raw)
#> # A tibble: 1 × 4
#>   check severity     n details                      
#>   <chr> <chr>    <int> <chr>                        
#> 1 ok    info         0 No validation issues detected
```

Look at an overlay for at least a few images before going further.
Points should sit on the features their labels describe.

``` r

one_image <- points_raw[points_raw$image_id == "H_211_E_U-1", ]
plot_points_on_image(
  one_image$image_path[1], one_image,
  label_col = "raw_label", point_size = 6
)
```

![Photoquadrat with numbered CPCe points and their labels drawn on
top.](script-workflow_files/figure-html/overlay-1.png)

[`write_qc_overlays()`](https://el-cordero.github.io/pointcoral/reference/write_qc_overlays.md)
writes one of these for every image.

## 4. Standardize labels

A crosswalk maps the short CPCe codes to full names, broad categories,
and classes for model training. The bundled crosswalk is an example.
Build your own from your CPCe code file.

``` r

crosswalk <- read_label_crosswalk(
  file.path(example_dir, "pointcoral_example_crosswalk.csv")
)
check_crosswalk(points_raw, crosswalk) |> dplyr::count(issue_type)
#> # A tibble: 2 × 2
#>   issue_type           n
#>   <chr>            <int>
#> 1 excluded_class       3
#> 2 unused_in_points   101

points <- standardize_labels(points_raw, crosswalk)
knitr::kable(head(points[c("raw_label", "full_label", "major_category", "class_id")], 5))
```

| raw_label | full_label      | major_category               | class_id |
|:----------|:----------------|:-----------------------------|---------:|
| SPO       | Sponge          | SPONGES (S)                  |        2 |
| S         | Sand            | SAND, PAVEMENT, RUBBLE (SPR) |        8 |
| CALG      | Coralline algae | CORALLINE ALGAE (CA)         |        7 |
| SPO       | Sponge          | SPONGES (S)                  |        2 |
| SPO       | Sponge          | SPONGES (S)                  |        2 |

The raw codes stay in the table. Use `unknown_action = "error"` to stop
on any code the crosswalk does not cover.

## 5. Summarize cover

Image cover is the share of points in each class. Points with no label,
and classes marked `include_in_analysis = FALSE` in the crosswalk (tape,
wand, and shadow in the example), are left out of both the count and the
total.

``` r

image_cover <- summarize_images(points, class_col = "major_category")
knitr::kable(head(image_cover, 6), digits = 1)
```

| site | transect | image_id | major_category | n | n_points | n_excluded | percent |
|:---|:---|:---|:---|---:|---:|---:|---:|
| Hole in the Wall | HIW_158_W_U | HIW_158_W_U-1 | CORAL (C) | 5 | 100 | 0 | 5 |
| Hole in the Wall | HIW_158_W_U | HIW_158_W_U-1 | CORALLINE ALGAE (CA) | 18 | 100 | 0 | 18 |
| Hole in the Wall | HIW_158_W_U | HIW_158_W_U-1 | MACROALGAE (MA) | 11 | 100 | 0 | 11 |
| Hole in the Wall | HIW_158_W_U | HIW_158_W_U-1 | PEYSSONNELIACEAE | 16 | 100 | 0 | 16 |
| Hole in the Wall | HIW_158_W_U | HIW_158_W_U-1 | SAND, PAVEMENT, RUBBLE (SPR) | 23 | 100 | 0 | 23 |
| Hole in the Wall | HIW_158_W_U | HIW_158_W_U-1 | SPONGES (S) | 27 | 100 | 0 | 27 |

Transect and site summaries average the image values and report the
standard error across images.

``` r

site_cover <- summarize_sites(points, class_col = "major_category")
cols <- c("site", "major_category", "n_units", "percent", "se_percent")
knitr::kable(head(site_cover[cols], 6), digits = 1)
```

| site             | major_category               | n_units | percent | se_percent |
|:-----------------|:-----------------------------|--------:|--------:|-----------:|
| Hole in the Wall | CORAL (C)                    |       1 |       5 |         NA |
| Hole in the Wall | CORALLINE ALGAE (CA)         |       1 |      18 |         NA |
| Hole in the Wall | MACROALGAE (MA)              |       1 |      11 |         NA |
| Hole in the Wall | PEYSSONNELIACEAE             |       1 |      16 |         NA |
| Hole in the Wall | SAND, PAVEMENT, RUBBLE (SPR) |       1 |      23 |         NA |
| Hole in the Wall | SPONGES (S)                  |       1 |      27 |         NA |

Each example site has one image, so the standard error is missing here.

## 6. Prepare training data

Split by transect so that overlapping photos never end up on both sides
of a train and test split.

``` r

points_split <- split_ml_points(
  points,
  split_by = "transect",
  train = 0.5, val = 0, test = 0.5,
  seed = 10
)
ml_points <- make_ml_points(points_split, class_col = "ml_class")
table(ml_points$split)
#> 
#>  test train 
#>   100   100
```

From here you can write point tables, image patches, and sparse masks.
The [machine learning
article](https://el-cordero.github.io/pointcoral/articles/machine-learning-outputs.html)
covers each one.

## 7. Run everything at once

[`run_pointcoral()`](https://el-cordero.github.io/pointcoral/reference/run_pointcoral.md)
repeats these steps and writes an organized output folder.

``` r

out_dir <- tempfile("pointcoral-")
result <- run_pointcoral(
  cpce_dir = example_dir,
  image_root = example_dir,
  out_dir = out_dir,
  crosswalk_path = file.path(example_dir, "pointcoral_example_crosswalk.csv"),
  recursive = FALSE,
  make_patches = FALSE,
  make_qc = FALSE,
  metadata = unique(points_raw[c("image_id", "transect")]),
  train = 0.5, val = 0, test = 0.5
)
list.files(out_dir, recursive = TRUE)
#>  [1] "ml/class_lookup.csv"                    
#>  [2] "ml/labels_test.csv"                     
#>  [3] "ml/labels_train.csv"                    
#>  [4] "ml/labels_val.csv"                      
#>  [5] "ml/labels.csv"                          
#>  [6] "ml/split_check.csv"                     
#>  [7] "qc/label_summary.csv"                   
#>  [8] "tables/class_lookup.csv"                
#>  [9] "tables/crosswalk_check.csv"             
#> [10] "tables/image_summary_clean_label.csv"   
#> [11] "tables/image_summary_ml_class.csv"      
#> [12] "tables/image_summary.csv"               
#> [13] "tables/points_clean.csv"                
#> [14] "tables/points_raw.csv"                  
#> [15] "tables/site_summary_clean_label.csv"    
#> [16] "tables/site_summary_ml_class.csv"       
#> [17] "tables/site_summary.csv"                
#> [18] "tables/transect_summary_clean_label.csv"
#> [19] "tables/transect_summary_ml_class.csv"   
#> [20] "tables/transect_summary.csv"            
#> [21] "tables/validation_report.csv"
```

The output folder is marked so that a later
[`read_cpce_folder()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_folder.md)
will not read it back in as data.
