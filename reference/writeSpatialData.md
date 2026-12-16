# Writing \`SpatialData\` components

Writing \`SpatialData\` components

## Usage

``` r
writeTable(x, i = NULL)
```

## Arguments

- x:

  `SpatialData` object.

- i:

  index or name of table element.

## Value

The \`SpatialData\` object passed in \`x\` (invisibly)

## Examples

``` r
# Write support is only for SpatialData stores associated with Zarr v3
zs <- file.path("extdata", "blobs.zarr")
zs <- system.file(zs, package="spatialdataR")

# move store to temporary location
td <- tempfile()
dir.create(td)
file.copy(zs, td, recursive=TRUE)
#> [1] TRUE
zs <- file.path(td, basename(zs))

# read store
sd <- readSpatialData(zs)

# update and write table back to disk
(tbl <- table(sd, 1))
#> class: SingleCellExperiment 
#> dim: 3 10 
#> metadata(0):
#> assays(1): X
#> rownames(3): channel_0_sum channel_1_sum channel_2_sum
#> rowData names(0):
#> colnames(10): 3 4 ... 15 16
#> colData names(0):
#> reducedDimNames(0):
#> mainExpName: NULL
#> altExpNames(0):
tbl[["index"]] <- seq_len(ncol(tbl))
table(sd,1) <- tbl
writeTable(sd, i=1)
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.
#> Warning: The `order` argument is deprecated and will be removed in a future version of Rarr.

# re-read to check the round trip
(sd <- readSpatialData(zs))
#> class: SpatialData
#> - images(2): blobs_image blobs_multiscale_image
#> - labels(2): blobs_labels blobs_multiscale_labels
#> - points(2):
#>   - blobs_points (200)
#>   - blobs_points3d (200)
#> - shapes(3):
#>   - blobs_circles (5,circle)
#>   - blobs_multipolygons (2,polygon)
#>   - blobs_polygons (5,polygon)
#> - tables(1):
#>   - table (3,10) [blobs_labels]
#> coordinate systems(5):
#> - global(9): blobs_image blobs_multiscale_image ... blobs_points
#>   blobs_points3d
#> - scale(1): blobs_labels
#> - translation(1): blobs_labels
#> - affine(1): blobs_labels
#> - sequence(1): blobs_labels
(tbl <- table(sd, 1))
#> class: SingleCellExperiment 
#> dim: 3 10 
#> metadata(0):
#> assays(1): X
#> rownames(3): channel_0_sum channel_1_sum channel_2_sum
#> rowData names(0):
#> colnames(10): 3 4 ... 15 16
#> colData names(1): index
#> reducedDimNames(0):
#> mainExpName: NULL
#> altExpNames(0):

# clean up
unlink(td, recursive=TRUE)
```
