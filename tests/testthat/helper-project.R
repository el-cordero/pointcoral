example_dir <- function() system.file("extdata", package = "pointcoral")

quiet <- function(code) suppressMessages(suppressWarnings(code))

new_project <- function(points = TRUE) {
  p <- create_project(tempfile("project_"), name = "Test")
  if (points) quiet(add_points(p, example_dir())) else quiet(add_photos(p, example_dir()))
}

# A flat image with a known pattern, so tests know the right answer.
noise_photo <- function(file, w = 300, h = 200, seed = 1, img = NULL) {
  if (is.null(img)) {
    set.seed(seed)
    small <- array(stats::runif(3 * 60 * 40), c(40, 60, 3))
    img <- magick::image_resize(magick::image_read(small), paste0(w, "x", h, "!"))
  }
  magick::image_write(img, file, format = if (grepl("png$", file)) "png" else "jpeg", quality = 95)
  file
}
