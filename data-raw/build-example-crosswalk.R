# The example crosswalk is edited directly in
# inst/extdata/pointcoral_example_crosswalk.csv. This script only checks it.
#
# Names follow the CPCe class list used for the Puerto Rico mesophotic
# transects. Codes that the list places in more than one category (AMP, HALI,
# POR) keep a category of their own so that users decide how to group them.

x <- readr::read_csv(
  "inst/extdata/pointcoral_example_crosswalk.csv",
  na = "", show_col_types = FALSE
)
stopifnot(
  !anyDuplicated(x$raw_code),
  !anyNA(x$full_label),
  # one ID and one color per category
  nrow(unique(x[c("major_category", "class_id", "color_hex")])) ==
    length(unique(x$major_category)),
  !any(x$include_in_analysis[x$major_category == "TAPE, WAND, SHADOW (TWS)"])
)
