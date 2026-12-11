x <- file.path("extdata", "blobs.zarr")
x <- system.file(x, package="spatialdataR")

test_that("readElement()", {
    typ <- c(
        images="SpatialDataImage", 
        labels="SpatialDataLabel", 
        points="SpatialDataPoint",
        shapes="SpatialDataShape", 
        tables="SingleCellExperiment")
    for (l in names(typ)) {
        f <- paste0(toupper(substr(l, 1, 1)), substr(l, 2, nchar(l)-1))
        y <- list.files(file.path(x, l), full.names=TRUE)[1]
        expect_s4_class(get(paste0("read", f))(y), typ[l])
    }
})

test_that("readSpatialData()", {
    expect_s4_class(y <- readSpatialData(x), "SpatialData")
    a <- list(images=TRUE, labels=TRUE, shapes=TRUE, points=TRUE, tables=FALSE)
    for (. in names(a)) {
        # setting any layer to FALSE skips it
        b <- c(list(x=x), a); b[[.]] <- FALSE
        obj <- do.call(readSpatialData, b)
        expect_length(get(.)(obj), 0)
        # specifying non-existent element fails
        b <- c(list(x=x), a); b[[.]] <- 100
        expect_error(do.call(readSpatialData, b))
        b <- c(list(x=x), a); b[[.]] <- "."
        expect_error(do.call(readSpatialData, b))
        # specifying element name works
        f <- paste0(substr(., 1, 1), substr(., 2, nchar(.)-1), "Names")
        b <- c(list(x=x), a); b[[.]] <- get(f)(y)[1]
        expect_silent(do.call(readSpatialData, b))
    }
})

test_that("all cells get distributed in colData and int_colData", {
    # https://github.com/HelenaLC/spatialdataR/issues/295
    p <- withr::local_tempfile()
    dir.create(p)
    file.copy(x, p, recursive=TRUE)
    p <- file.path(p, "blobs.zarr")
    # Manually remove all keys from anndata obj attrs
    Rarr::write_zarr_attributes(
        file.path(p, "tables", "table"),
        list(
            region_key = NULL,
            instance_key = NULL
        )
    )
    # Reconsolidate because consolidated metadata will be used if present
    Rarr::zarr_consolidate_metadata(p)
    sd <- readSpatialData(p)
    sce <- table(sd, i=1)
    icd <- int_colData(sce)
    cd <- colData(sce)
    expect_named(cd, c("instance_id", "region"))
    expect_named(icd, c("reducedDims", "altExps", "colPairs"))
})

test_that("read from S3", {
    skip_if_not(httpfs_available)
    pa <- "https://s3.embl.de/spatialdata-demo/BC_10x_xenium_sdata.zarr"
    x <- readSpatialData(pa, tables=FALSE)
    expect_s4_class(x, "SpatialData")
    expect_length(images(x), 2)
    expect_length(labels(x), 0)
    expect_length(points(x), 1)
    expect_length(shapes(x), 2)
    expect_length(tables(x), 0)

    # reading single element works & returns the same
    pa <- "https://s3.embl.de/spatialdata-demo/BC_10x_xenium_sdata.zarr/images/he_image"
    img <- readImage(pa)
    expect_identical(img, images(x)[[1]])
})

test_that("multipart parquets are read entirely", {
    # https://github.com/HelenaLC/spatialdataR/issues/287
    p <- withr::local_tempfile()
    dir.create(p)
    file.copy(x, p, recursive=TRUE)
    p <- file.path(p, "blobs.zarr")
    pp <- file.path(p, "points", "blobs_points")
    arrow::open_dataset(file.path(pp, "points.parquet", "part.0.parquet")) |>
        arrow::write_dataset(file.path(pp, "points.parquet"),
                             max_rows_per_file = 50, 
                             basename_template = "part.{i}.parquet")
    expect_true(length(list.files(pp)) > 1)
    expect_identical(
        readPoint(pp) |> data() |> collect(),
        readPoint(file.path(x, "points", "blobs_points")) |> data() |> collect()
    )
})

test_that("readPoint() handles 3D points", {
    y <- system.file("extdata", "blobs.zarr", package="spatialdataR")
    p <- readPoint(file.path(y, "points", "blobs_points3d"))
    expect_s4_class(p, "SpatialDataPoint")
    expect_length(axes(p), 3)
    # 'st_as_sf()' (used by 'centroids()') fails on non-GEOMETRY 'POINT_3D'
    xy <- centroids(p)
    expect_equal(names(xy)[1:3], c("x", "y", "z"))
    ref <- centroids(readPoint(file.path(y, "points", "blobs_points")))
    expect_equal(xy$z, ref$x / 2)
})
