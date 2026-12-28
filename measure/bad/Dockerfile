# A version that is bad on purpose: KIND is broken, errors or slow.
ARG GOOD
FROM $GOOD
ARG KIND
ENV BAD=$KIND NODE_OPTIONS="--require /app/bad.cjs"
COPY bad.cjs /app/bad.cjs
