# A version that is bad on purpose. KIND is broken (does not start), errors, slow or tables (a wrong change to the tables).
ARG GOOD KIND
FROM $GOOD AS website
COPY bad.cjs /app/bad.cjs
ENV NODE_OPTIONS="--require /app/bad.cjs"
FROM website AS broken
FROM website AS errors
FROM website AS slow
FROM $GOOD AS tables
COPY 999_wrong.sql /app/db/999_wrong.sql
FROM $KIND
ARG KIND
ENV BAD=$KIND
