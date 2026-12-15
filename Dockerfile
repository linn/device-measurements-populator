FROM node:26-trixie-slim@sha256:d1bc497dd8ceb2b022365a924f667bca16d1cfe64079911ede70f426a8346818

EXPOSE 3000

WORKDIR /usr/src/app

COPY . /usr/src/app

ARG VCS_REF
ARG VERSION
ARG BUILD_DATE

LABEL org.label-schema.vendor="Linn Products Ltd." \
      org.label-schema.build-date=$BUILD_DATE \
      org.label-schema.docker.dockerfile="/Dockerfile" \
      org.label-schema.version=$VERSION \
      org.label-schema.vcs-ref=$VCS_REF \
      org.label-schema.vcs-type="Git" \
      org.label-schema.vcs-url="https://github.com/linn/device-measurements-populator"

RUN npm ci --omit=dev --quiet

# npm is only a build tool here and its bundled tar carries advisories; nothing at runtime calls it, so it
# is removed last, after every step that needs it. The image scan reads the final filesystem, so a later
# layer is enough.
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx

# node directly, never `npm start`: npm runs the script under `sh -c`, which leaves node a grandchild
# of PID 1. The signal npm forwards on shutdown stops at that shell, so the drain never runs and every
# in-flight request is severed.
ENTRYPOINT [ "node", "./bin/www" ]