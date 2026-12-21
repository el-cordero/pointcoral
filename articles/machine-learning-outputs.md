# Machine learning outputs

pointcoral turns expert point annotations into training data. It does
not train models. This article uses the bundled example.

``` r

library(pointcoral)

example_dir <- system.file("extdata", package = "pointcoral")
crosswalk <- read_label_crosswalk(file.path(example_dir, "pointcoral_example_crosswalk.csv"))

points <- read_cpce_folder(example_dir, image_root = example_dir, recursive = FALSE) |>
  add_image_metadata(pattern = "^(.*)-([0-9]+)$", fields = c("transect", "frame")) |>
  standardize_labels(crosswalk)
```

## Choose the label

`raw_label`, `full_label`, `major_category`, and `ml_class` are all
available. Broad classes give more examples per class and less taxonomic
detail. Fix the class scheme before you train.

``` r

qc_label_summary(points, label_col = "ml_class") |> head(8)
#> # A tibble: 6 × 4
#>   summary_type  label                            n details             
#>   <chr>         <chr>                        <int> <chr>               
#> 1 class_balance SAND, PAVEMENT, RUBBLE (SPR)    74 Point count by label
#> 2 class_balance SPONGES (S)                     44 Point count by label
#> 3 class_balance CORALLINE ALGAE (CA)            31 Point count by label
#> 4 class_balance PEYSSONNELIACEAE                23 Point count by label
#> 5 class_balance MACROALGAE (MA)                 18 Point count by label
#> 6 class_balance CORAL (C)                       10 Point count by label
```

## Split by transect

Points from one photo share light, camera, and scene, and neighboring
photos on a transect often overlap. Splitting by transect keeps all of
them on one side.

``` r

points_split <- split_ml_points(
  points,
  split_by = "transect",
  train = 0.5, val = 0, test = 0.5,
  seed = 10
)
unique(points_split[c("transect", "split")])
#> # A tibble: 2 × 2
#>   transect    split
#>   <chr>       <chr>
#> 1 HIW_158_W_U train
#> 2 H_211_E_U   test
```

[`split_ml_points()`](https://el-cordero.github.io/pointcoral/reference/split_ml_points.md)
warns when a split gets no transects or when a class is missing from the
validation or test set. The class counts per split are stored in
`attr(points_split, "split_check")`.

## Point tables and class IDs

``` r

ml_points <- make_ml_points(points_split, class_col = "ml_class")
head(ml_points[c("image_id", "x_px", "y_px", "label", "class_id", "split")])
#> # A tibble: 6 × 6
#>   image_id       x_px  y_px label                        class_id split
#>   <chr>         <int> <int> <chr>                           <int> <chr>
#> 1 HIW_158_W_U-1    19    11 SPONGES (S)                         2 train
#> 2 HIW_158_W_U-1     6   107 SAND, PAVEMENT, RUBBLE (SPR)        8 train
#> 3 HIW_158_W_U-1    26   164 CORALLINE ALGAE (CA)                7 train
#> 4 HIW_158_W_U-1    69   201 SPONGES (S)                         2 train
#> 5 HIW_158_W_U-1    25   242 SPONGES (S)                         2 train
#> 6 HIW_158_W_U-1    42   304 SPONGES (S)                         2 train

out <- tempfile("pointcoral-ml-")
paths <- write_ml_points_csv(ml_points, out)
basename(unlist(paths))
#> [1] "labels.csv"       "class_lookup.csv" "labels_train.csv" "labels_val.csv"  
#> [5] "labels_test.csv"
```

Class IDs come from the crosswalk when it has them. Otherwise they
follow the sorted labels in your data, which can change from one dataset
to the next. Save `class_lookup.csv` and pass it back so every export
uses the same IDs.

``` r

lookup <- read.csv(paths$class_lookup)
same <- make_ml_points(points_split, class_col = "ml_class", class_lookup = lookup)
identical(same$class_id, ml_points$class_id)
#> [1] TRUE
```

## Patches

[`extract_point_patches()`](https://el-cordero.github.io/pointcoral/reference/extract_point_patches.md)
crops a square around each point and files it by split and class. Points
near an edge are skipped, or padded with black when `edge = "pad"`.

``` r

patches <- extract_point_patches(
  points_split[1:4, ],
  image_root = example_dir,
  out_dir = tempfile("pointcoral-patches-"),
  patch_size = 64,
  class_col = "ml_class",
  edge = "pad"
)
patches[c("image_id", "point_id", "label", "split")]
#> # A tibble: 4 × 4
#>   image_id      point_id label                        split
#>   <chr>            <int> <chr>                        <chr>
#> 1 HIW_158_W_U-1        1 SPONGES (S)                  train
#> 2 HIW_158_W_U-1        2 SAND, PAVEMENT, RUBBLE (SPR) train
#> 3 HIW_158_W_U-1        3 CORALLINE ALGAE (CA)         train
#> 4 HIW_158_W_U-1        4 SPONGES (S)                  train
```

![Twelve square crops centered on CPCe points, each labeled with its
class.](../reference/figures/sample-patch-contact-sheet.jpg)

Patch size is in pixels, so it only covers the same area of reef when
the photos share a scale.

## Sparse masks

[`make_sparse_masks()`](https://el-cordero.github.io/pointcoral/reference/make_sparse_masks.md)
writes an 8 bit PNG for each photo. Pixels within `radius` of a point
get that point’s class ID, and every other pixel gets `ignore_index`
(255), which the loss function should skip.

``` r

masks <- make_sparse_masks(
  points_split[points_split$image_id == "HIW_158_W_U-1", ],
  image_root = example_dir,
  out_dir = tempfile("pointcoral-masks-"),
  radius = 3,
  class_col = "ml_class"
)
masks[c("image_id", "n_points", "n_conflict_pixels")]
#> # A tibble: 1 × 3
#>   image_id      n_points n_conflict_pixels
#>   <chr>            <int>             <int>
#> 1 HIW_158_W_U-1      100                 0
```

![Colored disks at each CPCe point on a pale
background.](../reference/figures/sample-sparse-mask-preview.png)

Where disks overlap, a pixel takes the class of the nearest point.
`n_conflict_pixels` counts pixels close to points of different classes.
Class IDs must be between 0 and 255 and must differ from `ignore_index`.

## CoralNet

[`export_coralnet_points()`](https://el-cordero.github.io/pointcoral/reference/export_coralnet_points.md)
writes the `Name`, `Row`, and `Column` positions and the raw CPCe code
as `Label`, ready for a CoralNet annotation upload. Every code must
already exist in the CoralNet labelset.

``` r

csv <- export_coralnet_points(points, tempfile("pointcoral-coralnet-"))
head(read.csv(csv), 3)
#>                Name Row Column Label
#> 1 HIW_158_W_U-1.jpg  11     19   SPO
#> 2 HIW_158_W_U-1.jpg 107      6     S
#> 3 HIW_158_W_U-1.jpg 164     26  CALG
```
