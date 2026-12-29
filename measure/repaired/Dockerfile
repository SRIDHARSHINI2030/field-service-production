# The website's image with the repairs that its Linux has got since the base image was made. The base image is fixed to one
# exact build, so without this step a hole that was found last week would stay in until somebody chooses a newer one.
ARG IMAGE
FROM ${IMAGE}
USER 0
RUN apk upgrade --no-cache
USER 1000
