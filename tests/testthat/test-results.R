test_that("results agree with a direct count", {
  p <- set_photo_info(new_project(), info = data.frame(image_id = c("H_211_E_U-1", "HIW_158_W_U-1"), site = c("H", "HIW")))
  r <- write_results(p)
  x <- r[["Cover by site"]]
  n <- sum(p$points$label == "S" & p$points$image_id == "H_211_E_U-1")
  expect_equal(x$percent[x$site == "H" & x$category == "S"], 100 * n / 100)
  expect_equal(as.numeric(tapply(x$percent, x$site, sum)), c(100, 100))
  f <- file.path(p$path, "6_results", "Results.xlsx")
  expect_equal(readxl::excel_sheets(f), c("Summary", names(r)))
  # Every part of the file must be complete, or Excel offers to repair it.
  parts <- utils::unzip(f, exdir = tempfile())
  for (x in grep("worksheets/sheet[0-9]+.xml$", parts, value = TRUE)) {
    xml <- paste(readLines(x, warn = FALSE, encoding = "UTF-8"), collapse = "")
    expect_length(gregexpr("<worksheet[ >]", xml)[[1]], 1L)
    expect_match(xml, "</worksheet>$")
  }
  back <- readxl::read_excel(f, "Points")
  expect_equal(nrow(back), nrow(p$points))
})

test_that("unlabeled points are reported and not counted", {
  p <- new_project()
  p$points$label[1:10] <- NA
  a <- write_results(p)[["About"]]
  expect_equal(a$value[a$item == "Points without a label"], "10")
  expect_equal(a$value[a$item == "Points used for cover"], "190")
  expect_error(write_results(new_project(FALSE)), "no labeled points")
})

test_that("the report states what was done", {
  p <- flag_points(new_project(), "H_211_E_U-1", 3)
  h <- paste(readLines(write_report(p), encoding = "UTF-8"), collapse = "\n")
  expect_match(h, "200 points on 2 photos")
  expect_match(h, "1 point still flagged")
  expect_match(h, "data:image/png;base64,")
  expect_match(h, "Kohler")
  expect_no_match(h, ">NA<")
  expect_no_match(h, "@@", fixed = TRUE)
})

test_that("base64 is correct for every length", {
  for (n in 0:4) {
    f <- tempfile()
    writeBin(as.raw(c(77, 97, 110, 255)[seq_len(n)]), f)
    if (n > 0) expect_equal(pointcoral:::pc_base64(f), c("TQ==", "TWE=", "TWFu", "TWFu/w==")[n])
  }
})

test_that("exports use the edited labels", {
  p <- relabel_points(new_project(), "H_211_E_U-1", 1, "EDITED")
  f <- export_points(p, "table")
  x <- readr::read_csv(f, na = "", show_col_types = FALSE)
  expect_equal(sum(x$label == "EDITED"), 1L)
  expect_true(any(grepl("EDITED", readLines(list.files(dirname(export_points(p, "coralnet")), full.names = TRUE, recursive = TRUE, pattern = "coralnet.*csv$")[1]))))
  expect_length(write_overlays(p, "H_211_E_U-1"), 1L)
})

test_that("charts and tables hold for one site, many sites, and many categories", {
  make <- function(sites, cats) {
    x <- expand.grid(site = paste("Site", seq_len(sites)), category = paste("Category", seq_len(cats)))
    x$percent <- 100 / cats
    x$se_percent <- if (sites > 1) 1 else NA_real_
    x$n_photos <- 3
    x
  }
  for (n in list(c(1, 3), c(5, 6), c(11, 40))) {
    f <- pointcoral:::pc_cover_chart(make(n[1], n[2]), tempfile(fileext = ".png"))
    expect_gt(file.size(f), 5000)
  }
  m <- pointcoral:::pc_cover_matrix(make(5, 6))
  expect_equal(dim(m$mean), c(6L, 5L))
  expect_equal(colSums(m$mean), rep(100, 5))
  h <- pointcoral:::pc_cover_html(make(2, 40))
  expect_equal(sum(grepl("^<tr><td>", h)), 26L)
  expect_match(h, "Other, 15 categories</td><td class=\"num\">37.5<", all = FALSE)
  x <- make(1, 3)
  x$percent <- c(99.96, 0.04, 0)
  expect_match(pointcoral:::pc_cover_html(x), "&lt;0.1", all = FALSE)
})
