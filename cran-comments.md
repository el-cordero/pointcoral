## Submission

This is an update from pointcoral 0.1.0 to 0.2.0. It corrects coordinate
scaling and percent-cover calculations, adds sampling-metadata support, and
adds a reference to the published application article (doi:10.3390/jmse14232318).

## Test environments

- Ubuntu 22.04 (aarch64), R 4.5.3 (local)

## R CMD check results

See the check summary recorded with this submission.

## Downstream dependencies

There are currently no downstream dependencies on CRAN.

## Additional comments

The package imports Coral Point Count with Excel extensions (CPCe) files and
CPCe-derived local exports. It does not connect to MERMAID, CoralNet, or any
closed web platform.
