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
        affine=.ct_affine(CTlist(x)[[i]], axes(x, "name")),
        sequence=lapply(t, unlist),
        unlist(t))
    do.call(f, list(x, t, ...))
})

# matrix of affine transformation 'ct' for axes 'ax'; its rows follow
# the output & its columns the input axes of 'ct' (if these aren't
# specified, both are taken to be the element's axes 'el')
.ct_affine <- \(ct, ax, el=ax) {
    m <- ct$affine # matrix, or list of rows
    if (!is.matrix(m)) m <- do.call(rbind, lapply(m, unlist))
    i <- .ax_names(ct$input$axes %||% el)
    o <- .ax_names(ct$output$axes %||% el)
    if (!all(ax %in% i, ax %in% o)) stop(
        "in/output axes of 'affine' transformation ",
        "don't include '", paste(ax, collapse=""), "'")
    if (!identical(dim(m), c(length(o), length(i)+1L))) stop(
        "'affine' transformation data should be a ", length(o), "x",
        length(i)+1, " matrix according to its in/output axes")
    i <- match(ax, i)
    o <- match(ax, o)
    # other (e.g., channel) axes are dropped; these mustn't matter
    if (any(m[o, -c(i, ncol(m))] != 0)) stop(
        "'affine' transformation of '", paste(ax, collapse=""),
        "' depends on other axes; this isn't supported")
    m[o, c(i, ncol(m)), drop=FALSE]
}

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

# inverse of an affine transformation given as n x (n+1) matrix
# (linear part & translation); returned in the same layout
.inv_affine <- \(m) {
    n <- nrow(m)
    a <- tryCatch(solve(m[, -(n+1), drop=FALSE]), error=\(e)
        stop("'affine' transformation is not invertible"))
    cbind(a, -a %*% m[, n+1])
}

#' @importFrom dplyr mutate
#' @importFrom rlang call2 !!
.trans_f <- \(x, t, f=c("scale", "rotate", "translation", "affine"), rev=FALSE) {
    ST_Scale <- ST_Rotate <- ST_Translate <- ST_affine <- radius <- NULL # R CMD check
    
    # setup: length, identity, function
    f <- match.arg(f)
    n <- length(axes(x))
    map <- list(
        len=c(scale=n, rotate=1, translation=n, affine=n),
        ids=c(scale=1, rotate=0, translation=0),
        fns=c(scale="ST_Scale",
            rotate="ST_Rotate", 
            affine="ST_Affine",
            translation="ST_Translate"))

    # validation
    if (f != "affine") {
        stopifnot(length(t) == map$len[f]) 
    } else {
        stopifnot(dim(t) == map$len[f]+c(0,1))
    }
    stopifnot(
        is.numeric(t), is.finite(t), 
        f != "scale" || all(t > 0))

    # skip identity
    id <- switch(f, 
        rotate=(t %% 360 == 0), 
        affine=all(t == cbind(diag(nrow(t)), 0)),
        all(t == map$ids[f]))
    if (id) return(x)

    # (optional) reverse
    if (rev) t <- switch(f, scale=1/t, affine=.inv_affine(t), -t)
    
    # edge case: rescale radii
    if (f == "scale" && "radius" %in% names(x))
        data(x) <- mutate(data(x), radius=!!t[1]*radius)
    
    # dynamic injection 'ST_*(geo, v1, v2, ...)';
    # 'ST_Affine' expects the linear part by row, then offsets
    v <- switch(f,
        rotate=t*pi/180, # radians
        affine=unname(c(base::t(t[, -ncol(t)]), t[, ncol(t)])),
        t)
    data(x) <- mutate(data(x), geometry=!!call2(map$fns[f], quote(geometry), !!!v))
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
