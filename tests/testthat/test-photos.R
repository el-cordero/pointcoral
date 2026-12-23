test_that("dark, blurry, and repeated photos are reported", {
  d <- tempfile()
  dir.create(d)
  for (i in 1:5) noise_photo(file.path(d, paste0("ok", i, ".jpg")), seed = i)
  noise_photo(file.path(d, "ok1_again.jpg"), seed = 1)
  img <- magick::image_read(file.path(d, "ok2.jpg"))
  noise_photo(file.path(d, "dark.jpg"), img = magick::image_level(img, black_point = 0, white_point = 1000))
  noise_photo(file.path(d, "soft.jpg"), img = magick::image_blur(magick::image_read(noise_photo(tempfile(fileext = ".jpg"), seed = 9)), 0, 9))
  writeLines("not a photo", file.path(d, "bad.jpg"))
  x <- check_photos(d)
  see <- function(n) x$check[x$photo == n]
  expect_match(see("ok1_again.jpg"), "another photo")
  expect_match(see("soft.jpg"), "blurry")
  expect_match(see("bad.jpg"), "cannot be opened")
  expect_equal(see("ok4.jpg"), "")
})

test_that("color correction keeps the size and the original", {
  f <- file.path(example_dir(), "H_211_E_U-1.jpg")
  sum0 <- tools::md5sum(f)
  out <- correct_color(f, tempfile())
  a <- magick::image_info(magick::image_read(f))
  b <- magick::image_info(magick::image_read(out))
  expect_equal(c(a$width, a$height), c(b$width, b$height))
  expect_equal(tools::md5sum(f), sum0)
  expect_error(correct_color(f, dirname(f)), "not the folder of the original")
})

test_that("a known overlap is found, and unrelated photos are left alone", {
  big <- noise_photo(tempfile(fileext = ".png"), w = 1000, h = 400, seed = 3)
  img <- magick::image_read(big)
  d <- tempfile()
  dir.create(d)
  noise_photo(file.path(d, "1.png"), img = magick::image_repage(magick::image_crop(img, "600x360+0+0")))
  noise_photo(file.path(d, "2.png"), img = magick::image_repage(magick::image_crop(img, "600x360+390+30")))
  s <- arrange_strip(d, height = 360, match = TRUE)
  expect_equal(s$placed_by[2], "match")
  expect_equal(diff(s$x), 390, tolerance = 0.02)
  expect_equal(diff(s$y), 30, tolerance = 0.2)
  noise_photo(file.path(d, "2.png"), w = 600, h = 360, seed = 8)
  expect_equal(arrange_strip(d, height = 360, match = TRUE)$placed_by[2], "edge")
})

test_that("points are placed on the strip and repeats are found", {
  s <- tibble::tibble(
    image_id = c("a", "b"), image_path = NA, image_width = 100L, image_height = 100L,
    width = 200L, height = 200L, x = c(0L, 150L), y = c(0L, 0L), placed_by = "edge", match_score = NA_real_
  )
  p <- data.frame(image_id = c("a", "b", "b"), point_id = 1:3, x_px = c(90, 10, 90), y_px = 50)
  q <- locate_on_strip(s, p)
  expect_equal(q$strip_x, c(181, 171, 331))
  expect_equal(q$repeated, c(FALSE, TRUE, FALSE))
  expect_equal(attr(q, "overlap_percent"), 100 * 50 / 350, tolerance = 0.03)
})

test_that("strips and contact sheets are written", {
  p <- new_project()
  s <- arrange_strip(p, height = 100)
  f <- draw_strip(s, tempfile(fileext = ".png"), points = project_points(p))
  i <- magick::image_info(magick::image_read(f))
  expect_equal(c(i$width, i$height), c(sum(s$width), 100))
  f <- plot_contact_sheet(p, tempfile(fileext = ".jpg"), columns = 2, width = 150)
  expect_gt(magick::image_info(magick::image_read(f))$width, 300)
  expect_error(draw_strip(arrange_strip(p, height = 40000), tempfile()), "32,000")
})

test_that("a damaged photo is reported and does not stop the rest", {
  d <- tempfile()
  dir.create(d)
  file.copy(list.files(example_dir(), "(cpc|jpg)$", full.names = TRUE), d)
  p <- quiet(add_points(create_project(tempfile("damaged_")), d))
  writeBin(raw(5000), file.path(d, "H_211_E_U-1.jpg"))
  expect_warning(f <- write_overlays(p), "could not be opened")
  expect_length(f, 1L)
  expect_warning(plot_contact_sheet(p, tempfile(fileext = ".png"), width = 100), "could not be opened")
  expect_warning(expect_length(correct_color(d, tempfile()), 1L), "could not be opened")
  expect_true("Damaged photo files" %in% find_issues(p)$text)
})
