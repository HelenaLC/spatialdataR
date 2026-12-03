#' @name trans
#' @rdname trans
#' @title Transformations
#' @aliases transform scale rotate translation affine flip flop mirror sequence
#' 
#' @param x \code{SpatialData} element.
#' @param i scalar integer or string; target coordinate space.
#' @param t transformation data; exceptions: for \code{mirror}, controls
#'   whether to perform \bold{v}ertical or \bold{h}orizontal reflection;
#'   no data is needed for \code{flip} (\bold{v}) and \code{flop} (\bold{h}).
#' @param k scalar index specifying which scale to use; 
#'   \code{Inf} to use lowest available resolution;
#'   only applies to \code{SpatialDataArray}s (images, labels).
#' @param ... option arguments passed to and from other methods.
#' @param rev flag; should transformation(s) be reversed?
#' 
#' @returns \code{SpatialData} element with transformation(s) applied.
#' 
#' @examples
#' x <- file.path("extdata", "blobs.zarr")
#' x <- system.file(x, package="spatialdataR")
#' x <- readSpatialData(x, tables=FALSE)
#' 
#' # image
#' y <- x
#' image(y) <- scale(image(y), c(1, 1, 1/3))
#' dim(image(x))
#' dim(image(y))
#'   
#' # point
#' y <- x
#' point(y, "rot") <- rotate(point(y), 20)
#' point(y, "wide") <- scale(point(y), c(1.2, 1))
#' 
#' xy0 <- centroids(point(y))
#' xy1 <- centroids(point(y, "rot"))
#' xy2 <- centroids(point(y, "wide"))
#' 
#' plot(xy0[, c(1, 2)], asp=1)
#' points(xy1[, c(1, 2)], col=2)
#' points(xy2[, c(1, 2)], col=4)
#'   
#' # shape
#' y <- x
#' shape(y, "rot") <- rotate(shape(y), 5)
#' shape(y, "wide") <- scale(shape(y), c(1.2, 1))
#' shape(y, "left") <- translation(shape(y), c(-5, 0))
#' y["shapes", c("rot", "wide", "left")]
NULL

#' @export
#' @rdname trans
#' @importFrom BiocGenerics transform
setMethod("transform", "SpatialDataElement", \(x, i=1, ...) {
    i <- .val_id(i, CTname(x))
    f <- CTtype(x)[i]
    if (f == "identity") return(x)
    t <- CTdata(x, i)
    t <- switch(f, 
        affine=do.call(rbind, lapply(t, unlist)),
        sequence=lapply(t, unlist),
        unlist(t))
    do.call(f, list(x, t, ...))
})

#' @export
#' @rdname trans
#' @importFrom BiocGenerics sequence
setMethod("sequence", "SpatialDataElement", \(x, t, ..., rev=FALSE) {
    if (rev) t <- rev(t)
    for (. in seq_along(t)) {
        if (is.null(t[[.]])) next
        f <- names(t)[.]
        x <- do.call(f, list(x, t[[.]], ..., rev=rev))
    }
    return(x)
})

# array ----

.mirror <- \(x, t, k=1) {
    d <- length(dim(x)) == 3
    i <- if (d) c(1, 3, 2) else c(2, 1)
    data(x) <- list(aperm(data(x, k), i))
    rotate(x, t, k=1)
}

#' @export
#' @rdname trans
setMethod("mirror", "SpatialDataArray", \(x, t=c("v", "h"), k=1, ...) 
    switch(match.arg(t), v=flip, h=flop)(x, k))

#' @export
#' @rdname trans
setMethod("flip", "SpatialDataArray", \(x, k=1, ...) .mirror(x, -90, k))

#' @export
#' @rdname trans
setMethod("flop", "SpatialDataArray", \(x, k=1, ...) .mirror(x, 90, k))

# rotation matrix to rotate points counter-clockwise through an angle 't'
.R <- \(t) matrix(c(cos(t), -sin(t), sin(t), cos(t)), 2, 2)

#' @export
#' @rdname trans
#' @importFrom methods as
#' @importFrom BiocGenerics rotate
#' @importFrom S4Vectors metadata<-
setMethod("rotate", "SpatialDataArray", \(x, t, k=1, ..., rev=FALSE) {
    if (!requireNamespace("EBImage", quietly=TRUE))
        stop("install 'EBImage' to use this function")
    # negate angle since 'EBImage' rotates clockwise
    stopifnot(length(t) == 1, is.finite(t))
    if (t %% 360 == 0) return(x)
    if (rev) t <- -t
    if (length(d <- dim(data(x, k))) == 3) d <- d[-1]
    metadata(x)$wh <- lapply(rev(d), \(.) c(c(0, .) %*% .R(t*pi/180)))
    f <- \(.) EBImage::rotate(., -t) 
    a <- f(aperm(as.array(data(x, k))))
    metadata(x)$data_type <- data_type(x)
    data(x) <- list(as(aperm(a), "SparseArray"))
    return(x)
})

.trans_a <- \(x, t, f=c("scale", "translation"), k=1, rev=FALSE) {
    tryCatch(
        f <- match.arg(f),
        error=\(e) stop(
            "Only 'scale' and 'translation' transformations ",
            "are currently supported for images and labels."))
    d <- dim(data(x, k))
    n <- length(d)
    
    # setup: identity, operator
    map <- list(
        ids=c(scale=1, translation=0),
        ops=c(scale="*", translation="+"))
    
    # validation & identity check
    stopifnot(is.numeric(t), is.finite(t), length(t) == n)
    if (all(t == map$ids[f])) return(x)
    if (rev) t <- if (f == "scale") 1/t else -t
    
    # project to spatial (XY) dims
    ax <- .get_xy_axes(x)
    xy <- c(ax$x, ax$y)
    .t <- t[xy]
    .d <- d[xy]
    
    # update 'wh' metadata
    wh <- metadata(x)$wh %||% list(c(0, .d[1]), c(0, .d[2]))
    op <- get(map$ops[f])
    metadata(x)$wh <- mapply(op, .t, wh, SIMPLIFY=FALSE)
    return(x)
}

#' @export
#' @rdname trans
#' @importFrom BiocGenerics scale
setMethod("scale", "SpatialDataArray",
    \(x, t, ...) .trans_a(x, t, "scale", ...))

#' @export
#' @rdname trans
setMethod("translation", 
    c("SpatialDataArray", "numeric"), 
    \(x, t, ...) .trans_a(x, t, "translation", ...))

# point/shape ----

#' @importFrom dplyr mutate
#' @importFrom rlang call2 !!
.trans_f <- \(x, t, f=c("scale", "rotate", "translation", "affine"), rev=FALSE) {
    ST_Scale <- ST_Rotate <- ST_Translate <- ST_affine <- radius <- NULL # R CMD check
    
    # setup: length, identity, function
    f <- match.arg(f)
    n <- length(axes(x))
    map <- list(
        len=c(scale=n, rotate=1, translation=n),
        ids=c(scale=1, rotate=0, translation=0, affine=1),
        fns=c(scale="ST_Scale",
            rotate="ST_Rotate", 
            affine="ST_Affine",
            translation="ST_Translate"))

    # validation
    if (f != "affine") {
        stopifnot(length(t) == map$len[f]) 
    } else {
        # Affine: always a matrix with n rows and n+1 columns
        stopifnot(
            is.matrix(t),
            ncol(t) == nrow(t) + 1,
            # We can do a 2D or a 3D affine of 3D point set
            nrow(t) <= n
        )
    }
    stopifnot(
        is.numeric(t), is.finite(t), 
        f != "scale" || all(t > 0))

    # skip identity
    id <- switch(f, 
        rotate=(t %% 360 == 0), 
        all(t == map$ids[f]))
    if (id) return(x)

    # (optional) reverse
    if (rev) t <- switch(f, scale=1/t, -t)
    
    # edge case: rescale radii
    if (f == "scale" && "radius" %in% names(x))
        data(x) <- mutate(data(x), radius=!!t[1]*radius)
    
    # dynamic injection 'ST_*(geo, v1, v2, ...)'
    fn <- map$fns[f]
    v <- switch(f, rotate=t*pi/180, t) # radians
    # 'ST_Translate' does not handle 3D translations correctly, so use
    # 'ST_Affine' with an identity linear part and the offsets instead
    # TODO: Verify and report upstream (duckdb/duckdb-spatial) if confirmed.
    if (f == "translation" && n == 3) {
        fn <- "ST_Affine"
        v <- c(1, 0, 0, 0, 1, 0, 0, 0, 1, v)
    }
    data(x) <- mutate(data(x), geometry=!!call2(fn, quote(geometry), !!!v))
    return(x)
}

#' @export
#' @rdname trans
#' @importFrom BiocGenerics rotate
setMethod("rotate", "SpatialDataFrame",
    \(x, t, ...) .trans_f(x, t, "rotate", ...))

#' @export
#' @rdname trans
#' @importFrom BiocGenerics scale
setMethod("scale", "SpatialDataFrame",
    \(x, t, ...) .trans_f(x, t, "scale", ...))

#' @export
#' @rdname trans
setMethod("translation", 
    c("SpatialDataFrame", "numeric"), 
    \(x, t, ...) .trans_f(x, t, "translation", ...))

#' @export
#' @rdname trans
setMethod("affine", 
    c("SpatialDataFrame", "matrix"), 
    \(x, t, ...) .trans_f(x, t, "affine", ...))
