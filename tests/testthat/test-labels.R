write_codes <- function() {
  f <- tempfile(fileext = ".txt")
  writeLines(c(
    "3", '"C","Coral"', '"CA","Coralline algae"', '"TWS","Tape, wand, shadow"',
    '"AA","Agaricia agaricites","C"', '"NA","Neogoniolithon accretum","CA"',
    '"AMP","Amphiroa","CA"', '"AMP","Amphiroa","C"', '"TAPE","Tape","TWS"',
    "NOTES,NOTES,NOTES", '"BL","Bleached coral point","NA"'
  ), f)
  f
}

test_that("CPCe code files are read, including the code NA", {
  x <- quiet(read_label_list(write_codes()))
  expect_equal(x$label, c("AA", "NA", "AMP", "TAPE"))
  expect_equal(x$group[1:2], c("Coral", "Coralline algae"))
  expect_equal(x$include, c(TRUE, TRUE, TRUE, FALSE))
  expect_equal(attr(x, "notes")$note, "BL")
})

test_that("a code listed in two categories stays on its own", {
  expect_message(x <- read_label_list(write_codes()), "kept separate")
  expect_equal(x$group[x$label == "AMP"], "Amphiroa")
})

test_that("label tables are read", {
  f <- tempfile(fileext = ".csv")
  writeLines(c("Code,Name,Category", "NA,Neogoniolithon accretum,Coralline", "S,Sand,Sediment"), f)
  x <- read_label_list(f)
  expect_equal(x$label, c("NA", "S"))
  expect_equal(x$group, c("Coralline", "Sediment"))
  writeLines(c("a,b", "1,2"), f)
  expect_error(read_label_list(f), "code column")
})

test_that("groups change only what is asked for", {
  pts <- data.frame(raw_label = c("AMP", "HALI", "S", NA))
  x <- group_labels(pts, list(Algae = c("AMP", "HALI")))
  expect_equal(x$group, c("Algae", "Algae", "S", NA))
  expect_equal(x$raw_label, pts$raw_label)
  expect_error(group_labels(pts, list(a = "S", b = "S")), "one group")
  expect_error(group_labels(pts, list("S")), "names")
})

test_that("the bundled crosswalk leaves the disputed codes separate", {
  x <- readr::read_csv(file.path(example_dir(), "pointcoral_example_crosswalk.csv"), na = "", show_col_types = FALSE)
  col <- intersect(c("raw_code", "cpce_code", "code"), names(x))[1]
  g <- x$major_category[match(c("AMP", "HALI", "POR"), x[[col]])]
  expect_equal(length(unique(g)), 3L)
  expect_false(any(g %in% x$major_category[!x[[col]] %in% c("AMP", "HALI", "POR")]))
})
