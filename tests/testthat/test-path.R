require(SingleCellExperiment, quietly=TRUE)
zs <- file.path("extdata", "blobs.zarr")
zs <- system.file(zs, package="spatialdataR")
sd <- readSpatialData(zs)

test_that("path,sdata", {
    expect_equal(path(sd), zs)
})

test_that("path,image", {
    x <- path(image(sd))
    expect_length(x, 1)
    expect_type(x, "character")
    expect_true(file.info(x)$isdir)
    
    x <- path(SpatialDataImage())
    expect_length(x, 1)
    expect_true(is.na(x))
    expect_type(x, "character")
})

test_that("path,label", {
    x <- path(label(sd))
    expect_length(x, 1)
    expect_type(x, "character")
    expect_true(file.info(x)$isdir)
    
    x <- path(SpatialDataLabel())
    expect_length(x, 1)
    expect_true(is.na(x))
    expect_type(x, "character")
})

test_that("path,shape", {
    x <- path(shape(sd))
    expect_length(x, 1)
    expect_type(x, "character")
    expect_true(file.exists(x))
    expect_true(endsWith(x, ".parquet"))
    
    x <- path(SpatialDataShape())
    expect_length(x, 1)
    expect_true(is.na(x))
    expect_type(x, "character")
})

test_that("path,point", {
    x <- path(point(sd))
    expect_length(x, 1)
    expect_type(x, "character")
    expect_true(file.exists(x))
    expect_true(endsWith(x, ".parquet"))
    
    x <- path(SpatialDataPoint())
    expect_length(x, 1)
    expect_true(is.na(x))
    expect_type(x, "character")
})

test_that("path,table", {
    x <- path(table(sd))
    expect_length(x, 1)
    expect_type(x, "character")
    expect_true(file.info(x)$isdir)
    
    x <- path(SingleCellExperiment())
    expect_length(x, 1)
    expect_true(is.na(x))
    expect_type(x, "character")
})
