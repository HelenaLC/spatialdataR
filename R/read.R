#' @name readSpatialData
#' @title Reading `SpatialData`
#'
#' @aliases readImage readLabel readPoint readShape readTable
#'
#' @param x
#'   For \code{readImage/Label/Point/Shape/Table},
#'   path to a \code{SpatialData} element.
#'   For \code{readSpatialData},
#'   path to a \code{SpatialData}-.zarr store.
#' @param images,labels,points,shapes,tables
#'   Control which elements should be read for each layer.
#'   The default, NULL, reads all elements; alternatively, may be FALSE
#'   to skip a layer, or a integer vector specifying which elements to read.
#' @param ... option arguments passed to and from other methods.
#'
#' @details
#' The instances of a shape element are identified by the index of the
#' \code{GeoDataFrame} it was written from. If the .parquet file stores
#' that index as a column, \code{readShape} uses it as the element's
#' \code{instance_key}, so that tables are matched by id.
#'
#' @return
#' \itemize{
#' \item{For \code{readSpatialData}, a \code{SpatialData}.},
#' \item{For element readers, 
#' a \code{SpatialDataImage/Label/Point/Shape} 
#' or \code{SingleCellExperiment}.}}
#'
#' @examples
#' zs <- file.path("extdata", "blobs.zarr")
#' zs <- system.file(zs, package="spatialdataR")
#'
#' # read complete Zarr store
#' (sd <- readSpatialData(zs))
#'
#' # helper that gets path to last element in layer 'l'
#' fn <- \(.) tail(list.dirs(file.path(zs, .), 
#'                 full.names=TRUE, recursive = FALSE), 1)
#'
#' # read individual elements
#' (i <- readImage(fn("images")))
#' channels(i)
#' 
#' (p <- readPoint(fn("points")))
#' as.data.frame(head(p))
#' 
#' (s <- readShape(fn("shapes")))
#' data(s)
NULL

#' @importFrom Rarr read_zarr_attributes
#' @importFrom ZarrArray ZarrArray
.readArray <- function(x, ...) {
    md <- read_zarr_attributes(x)
    mdattr <- SpatialDataAttrs(md)
    # TODO: paths to datasets have to be validated properly in the future
    # https://ngff.openmicroscopy.org/specifications/0.5/index.html#images
    # The name of the array is arbitrary with the ordering defined by
    # by the "multiscales" metadata, but is often a sequence starting at 0.
    ds <- .validate_multiscales_paths(x, datasets(mdattr))
    ds <- file.path(x, ds)
    as <- lapply(ds, ZarrArray)
    list(array=as, mdattr=mdattr)
}

#' @rdname readSpatialData
#' @export
readImage <- function(x, ...) {
    l <- .readArray(x, ...)
    SpatialDataImage(data=l$array, meta=l$mdattr, ...)
}

#' @rdname readSpatialData
#' @export
readLabel <- function(x, ...) {
    l <- .readArray(x, ...)
    SpatialDataLabel(data=l$array, meta=l$mdattr, ...)
}

#' @rdname readSpatialData
#' @importFrom duckspatial ddbs_open_dataset as_duckspatial_df
#' @importFrom Rarr read_zarr_attributes
#' @importFrom dplyr sql
#' @export
readPoint <- function(x, ...) {
    pq <- file.path(x, "points.parquet", "*.parquet")
    md <- read_zarr_attributes(x)
    ax <- unlist(md$axes)
    src <- dirname(pq)
    conn <- .conn()
    s3_client <- Rarr:::.create_s3_client(path = x)
    if (!is.null(s3_client)) {
        # To use globbing on remote stores, we need to use the S3
        # API.
        ep <- sub("/$", "", s3_client$.internal$config$endpoint)
        pq <- paste0("s3://", sub("^(https?://[^/]+/)", "", pq))
        DBI::dbExecute(conn, sprintf("SET s3_endpoint='%s'", ep))
        DBI::dbExecute(conn, "SET s3_url_style=path")
    }
    if (length(ax) == 2L) {
        pt <- sprintf("ST_Point(%s, %s)", ax[1], ax[2])
    } else if (length(ax) == 3L) {
        # 'POINT_3D' is a native type that 'st_as_sf' can't convert
        # and it needs to be cast to ::GEOMETRY
        pt <- sprintf("ST_Point3D(%s, %s, %s)::GEOMETRY", ax[1], ax[2], ax[3])
    } else {
        stop("unsupported number of point axes: ", length(ax))
    }
    df <- ddbs_open_dataset(pq, conn=conn) |>
        mutate(geometry=sql(pt)) |>
        as_duckspatial_df(crs=NA_character_) |>
        select(-all_of(ax))
    attr(df, "source_path") <- src
    SpatialDataPoint(data=df, meta=SpatialDataAttrs(md))
}

#' @rdname readSpatialData
#' @importFrom Rarr read_zarr_attributes
#' @importFrom duckspatial ddbs_open_dataset
#' @export
readShape <- function(x, ...) {
    md <- read_zarr_attributes(x)
    # "shapes.parquet" currently hardcoded in SpatialData.io
    pq <- file.path(x, "shapes.parquet")
    df <- ddbs_open_dataset(pq, conn=.conn(), crs=NA_character_)
    attr(df, "source_path") <- pq
    # instances are identified by the index of the GeoDataFrame;
    # if stored as a column, use that as the instance key
    if (is.null(md$spatialdata_attrs$instance_key)) {
        ik <- .pq_index(pq)
        if (isTRUE(ik %in% colnames(df)))
            md$spatialdata_attrs$instance_key <- ik
    }
    SpatialDataShape(data=df, meta=SpatialDataAttrs(md))
}

# name of the column that holds the index in a
# .parquet file written by pandas; NULL if there is none
#' @importFrom DBI dbGetQuery
#' @importFrom jsonlite parse_json
.pq_index <- \(pq) {
    # the metadata are in the file's footer,
    # so the data aren't read (or downloaded)
    q <- "SELECT value FROM parquet_kv_metadata(?) WHERE key = 'pandas'::BLOB"
    md <- dbGetQuery(.conn(), q, params=list(pq))$value
    if (length(md) != 1) return(NULL)
    ix <- tryCatch(error=\(e) NULL, parse_json(
        rawToChar(md[[1]]), simplifyVector=TRUE)[["index_columns"]])
    # a range index is listed as a dictionary, not by name
    if (is.character(ix) && length(ix) == 1) ix
}

#' @export
#' @rdname readSpatialData
#' @importFrom anndataR read_zarr
#' @importFrom S4Vectors metadata metadata<-
#' @importFrom SummarizedExperiment colData colData<-
#' @importFrom SingleCellExperiment int_colData int_colData<- int_metadata int_metadata<-
#' @importFrom Rarr read_zarr_attributes
readTable <- function(x) {
    suppressWarnings({ # suppress warnings related to hidden files
        sce <- anndataR::read_zarr(x, as="SingleCellExperiment", backed = TRUE)
    })
    # move these to 'int_metadata'
    nm <- "spatialdata_attrs"
    md <- Rarr::read_zarr_attributes(x)
    int_metadata(sce)[[nm]] <- md
    int_metadata(sce)$source_path <- x
    metadata(sce)[[nm]] <- NULL
    # move these to 'int_colData'
    md <- unlist(md)
    cd <- colData(sce)
    icd <- int_colData(sce)
    is_key <- names(cd) %in% md
    int_colData(sce) <- cbind(icd, cd[is_key])
    colData(sce) <- cd[!is_key]
    return(sce)
}

#' @rdname readSpatialData
#' @importFrom Rarr read_zarr_consolidated_metadata
#' @export
readSpatialData <- function(x,
    images=TRUE, labels=TRUE, points=TRUE,
    shapes=TRUE, tables=TRUE) {
    args <- as.list(environment())[.LAYERS]
    skip <- vapply(args, isFALSE, logical(1))

    x <- Rarr:::.normalize_array_path(source_path <- x)
    store_meta <- read_zarr_consolidated_metadata(x, consolidate = "missing")
    
    # helper for layer reading
    .readLayer <- \(l) {
        # 'j' are the paths on disk, 'nms' are their basenames
        # The regex catches only the first level of elements in the layer, 
        # e.g. "images/dapi", "images/morphology", etc.
        j <- paste0("^", l, "/[^/]+$") # nolint: absolute_path_linter.
        j <- grepv(j, names(store_meta)) 
        j <- paste0(x, j, recycle0=TRUE)
        nms <- names(j) <- basename(j)
        opt <- args[[l]]
        if (!isTRUE(opt)) {
            # validate each requested element
            j <- j[vapply(opt, .val_id, integer(1), ok=nms, nm=l)]
        }
        f <- paste0("read", toupper(substr(l, 1, 1)), substr(l, 2, nchar(l)-1))
        lapply(j, f)
    }
    
    names(ls) <- ls <- .LAYERS[!skip]
    sd <- lapply(ls, .readLayer)
    sd <- do.call(SpatialData, sd)
    metadata(sd)$source_path <- source_path
    sd
}
