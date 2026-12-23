table_file <- function(x) {
  f <- tempfile(fileext = ".csv")
  utils::write.csv(x, f, row.names = FALSE)
  f
}
map <- c(photo = "File", x = "PosX", y = "PosY", label = "Taxon")

test_that("formats are recognized", {
  expect_equal(detect_point_format(file.path(example_dir(), "HIW_158_W_U-1.cpc")), "cpce")
  expect_equal(detect_point_format(table_file(data.frame(Name = "a.jpg", Row = 1, Column = 2, Label = "S"))), "coralnet")
  expect_equal(detect_point_format(table_file(data.frame(File = "a.jpg", PosX = 1))), "table")
  expect_equal(detect_point_format(file.path(example_dir(), "HIW_158_W_U-1.jpg")), "unknown")
})

test_that("any table can be imported by naming its columns", {
  f <- table_file(data.frame(File = "HIW_158_W_U-1.jpg", PosX = c(10, 400), PosY = c(20, 300), Taxon = c("NA", "Sand")))
  x <- import_points(f, columns = map, photos = example_dir())
  expect_equal(x$x_px, c(10L, 400L))
  expect_equal(x$raw_label, c("NA", "Sand"))
  expect_equal(x$image_width, c(900L, 900L))
  expect_error(import_points(f, columns = c(photo = "Nope")), "no column")
  odd <- table_file(data.frame(File = "a.jpg", Left = 1, Top = 2, Taxon = "S"))
  expect_error(import_points(odd), "Which column")
})

test_that("CoralNet row and column are not swapped", {
  f <- table_file(data.frame(Name = "HIW_158_W_U-1.jpg", Row = 20, Column = 10, Label = "S"))
  x <- import_points(f, photos = example_dir())
  expect_equal(c(x$x_px, x$y_px), c(10L, 20L))
})

test_that("fractions and numbering from 1 are handled", {
  f <- table_file(data.frame(File = "HIW_158_W_U-1.jpg", PosX = c(0, 0.5, 1), PosY = c(0, 0.5, 1), Taxon = "S"))
  x <- import_points(f, columns = map, photos = example_dir(), units = "fraction")
  expect_equal(x$x_px, c(0L, 450L, 899L))
  h <- x$image_height[1]
  f <- table_file(data.frame(File = "HIW_158_W_U-1.jpg", PosX = c(1, 900), PosY = c(1, h), Taxon = "S"))
  expect_warning(import_points(f, columns = map, photos = example_dir()), "count from 1")
  x <- import_points(f, columns = map, photos = example_dir(), first_pixel = 1)
  expect_equal(x$x_px, c(0L, 899L))
})

test_that("one damaged file does not stop the others", {
  d <- tempfile()
  dir.create(d)
  file.copy(list.files(example_dir(), "(cpc|jpg)$", full.names = TRUE), d)
  writeBin(raw(500), file.path(d, "broken.cpc"))
  expect_warning(x <- import_points(d), "could not be read")
  expect_equal(length(unique(x$image_id)), 2L)
  expect_named(attr(x, "problems"))
})

test_that("photos with the same name are matched to the file beside them", {
  d <- tempfile()
  for (s in c("a", "b")) {
    dir.create(file.path(d, s), recursive = TRUE)
    file.copy(file.path(example_dir(), c("HIW_158_W_U-1.cpc", "HIW_158_W_U-1.jpg")), file.path(d, s))
  }
  x <- quiet(import_points(d))
  expect_equal(basename(dirname(x$image_path)), basename(dirname(x$source_file)))
  p <- quiet(add_points(create_project(tempfile("twins_")), d))
  expect_equal(nrow(p$photos), 2L)
  expect_equal(unname(table(p$points$image_id)), unname(table(c(rep("a", 100), rep("b", 100)))), ignore_attr = TRUE)
})

test_that("a point file saved twice is counted once", {
  d <- tempfile()
  dir.create(d)
  file.copy(list.files(example_dir(), "(cpc|jpg)$", full.names = TRUE), d)
  file.copy(file.path(d, "HIW_158_W_U-1.cpc"), file.path(d, "AAA_copy.cpc"))
  expect_warning(x <- import_points(d), "counted once")
  expect_equal(as.vector(table(x$image_id)), c(100L, 100L))
  expect_true("HIW_158_W_U-1.cpc" %in% basename(x$source_file))
  expect_false("AAA_copy.cpc" %in% basename(x$source_file))
  expect_warning(y <- read_cpce_folder(d, image_root = d), "counted once")
  expect_equal(nrow(y), 200L)
  p <- quiet(add_points(create_project(tempfile("copy_")), d))
  expect_true(file.exists(file.path(p$path, "2_original_data", "AAA_copy.cpc")))
})

test_that("two different readings of one photo are not mixed", {
  one <- table_file(data.frame(File = "a.jpg", PosX = 1:3, PosY = 1:3, Taxon = c("S", "S", "S")))
  two <- table_file(data.frame(File = "a.jpg", PosX = 1:3, PosY = 1:3, Taxon = c("S", "C", "S")))
  expect_warning(expect_warning(x <- import_points(c(one, two), columns = map), "differently"), "Could not match")
  expect_equal(x$raw_label, c("S", "S", "S"))
  more <- table_file(data.frame(File = "a.jpg", PosX = 7:8, PosY = 7:8, Taxon = "C"))
  x <- quiet(import_points(c(one, more), columns = map))
  expect_equal(x$point_id, 1:5)
})

test_that("a name used in two folders stays two photos even without the photos", {
  d <- tempfile()
  for (s in c("May", "June")) {
    dir.create(file.path(d, s), recursive = TRUE)
    file.copy(file.path(example_dir(), "HIW_158_W_U-1.cpc"), file.path(d, s))
  }
  p <- quiet(add_points(create_project(tempfile("months_")), d))
  expect_setequal(p$photos$image_id, c("HIW_158_W_U-1 (May)", "HIW_158_W_U-1 (June)"))
  expect_equal(as.vector(table(p$points$image_id)), c(100L, 100L))
  for (s in c("May", "June")) file.copy(file.path(example_dir(), "HIW_158_W_U-1.jpg"), file.path(d, s))
  p <- add_photos(p, d)
  expect_equal(nrow(p$photos), 2L)
  expect_equal(basename(dirname(p$photos$image_path)), sub(".*\\((.*)\\)", "\\1", p$photos$image_id))
})

test_that("renamed photos are recognized only when the size settles it", {
  d <- tempfile()
  dir.create(d)
  cpc <- file.path(example_dir(), "HIW_158_W_U-1.cpc")
  head <- strsplit(readLines(cpc, 1), ",")[[1]]
  size <- as.numeric(head[3:4]) / 15
  file.copy(cpc, d)
  noise_photo(file.path(d, "New name 01.jpg"), w = size[1], h = size[2])
  noise_photo(file.path(d, "Other.jpg"), w = size[1] - 40, h = size[2])
  expect_message(x <- import_points(d), "renamed")
  expect_equal(basename(x$image_path[1]), "New name 01.jpg")
  noise_photo(file.path(d, "Same size.jpg"), w = size[1], h = size[2], seed = 2)
  expect_warning(x <- import_points(d), "Could not match")
  expect_true(all(is.na(x$image_path)))
})

test_that("point files can be looked at before import", {
  x <- preview_points(example_dir())
  expect_equal(x$format, "cpce")
  expect_match(x$summary, "2 CPCe files found")
  f <- tempfile(fileext = ".csv")
  utils::write.csv(data.frame(File = "a.jpg", X = 1, Y = 2, Taxon = "SPO"), f, row.names = FALSE)
  expect_equal(unname(preview_points(f)$guess[["photo"]]), "file")
  expect_error(preview_points(tempfile()), "Not found")
})
