# Retrieve `SpatialData` on-disk paths

Retrieve the on-disk paths of a `SpatialData` store or its elements

## Usage

``` r
# S4 method for class 'SpatialDataArray'
path(object, ...)

# S4 method for class 'SpatialDataFrame'
path(object, ...)

# S4 method for class 'SingleCellExperiment'
path(object, ...)

# S4 method for class 'SpatialData'
path(object, ...)
```

## Arguments

- object:

  [`SpatialData`](https://helenalc.github.io/spatialdataR/reference/SpatialData.md)
  object or one of its elements.

- ...:

  ignored.

## Value

for single elements, a character string; for
[SpatialData](https://helenalc.github.io/spatialdataR/reference/SpatialData.md)
objects, if `simplify=TRUE` (default), a `tibble` where rows=elements
and columns=layers/elements/paths. if `simplify=FALSE`, a depth-3 list
where levels=layers/elements/paths.

## Examples

``` r
zs <- file.path("extdata", "blobs.zarr")
zs <- system.file(zs, package="spatialdataR")
sd <- readSpatialData(zs)

# object-wide
path(sd)
#> [1] "/home/runner/work/_temp/Library/spatialdataR/extdata/blobs.zarr"

# element-wise
path(shape(sd))
#> [1] "/home/runner/work/_temp/Library/spatialdataR/extdata/blobs.zarr/shapes/blobs_circles/shapes.parquet"
path(image(sd))
#> [1] "/home/runner/work/_temp/Library/spatialdataR/extdata/blobs.zarr/images/blobs_image"
path(table(sd))
#> [1] "/home/runner/work/_temp/Library/spatialdataR/extdata/blobs.zarr/tables/table"
```
