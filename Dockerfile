FROM node:26.15.1-alpine
# Node 26 images ship no Yarn and no Corepack. ergogen-gui needs Yarn 1: it ships only a
# yarn.lock, and its own lifecycle scripts call yarn.
RUN apk add --no-cache bash git && npm install -g yarn@1.22.22
# Run as uid 19001, which owns nothing on the host, rather than the image's
# "node" user (uid 1000, usually the host's first user).
RUN addgroup -g 19001 ergogen && adduser -D -u 19001 -G ergogen ergogen
WORKDIR /app
RUN chown ergogen:ergogen /app
USER ergogen

# Clone a pinned ergogen-gui and install deps. The repo's postinstall runs
# patch_ergogen.sh, which clones the @ceoloide and @infused-kim footprint
# libraries at HEAD and registers them in src/footprints/index.js. We leave
# that patch flow untouched and only add our own footprints on top.
RUN git clone --branch v20251103 --depth 1 https://github.com/ergogen/ergogen-gui.git . && \
    yarn install --frozen-lockfile

# Add our custom footprints (not part of any upstream library) so the GUI can
# render configs that use them.
COPY --chown=ergogen:ergogen \
    ergogen/footprints/diode_sod123.js \
    ergogen/footprints/mcu_liatris.js \
    ergogen/footprints/r_0805.js \
    ergogen/footprints/sod-123fl.js \
    ergogen/footprints/sod-123w.js \
    ergogen/footprints/sw_skqgabe010.js \
    ergogen/footprints/trrs_hc_pj320a.js \
    node_modules/ergogen/src/footprints/

# Register our custom footprints; the grep fails the build if the sed no-ops
# (e.g. the index.js format changed upstream) instead of failing silently in the GUI.
RUN FP=node_modules/ergogen/src/footprints/index.js && \
    for fp in diode_sod123 mcu_liatris r_0805 sod-123fl sod-123w sw_skqgabe010 trrs_hc_pj320a; do \
        sed -i "s|^};|  '$fp': require('./$fp'),\n};|" "$FP"; \
    done && \
    grep -q "'diode_sod123'" "$FP" && \
    rm -rf node_modules/.cache

ENV HOST=0.0.0.0 PORT=80
EXPOSE 80
CMD ["yarn", "start"]
