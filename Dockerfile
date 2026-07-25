# Base image
FROM node:20-bookworm-slim

# Copy repository
COPY . /metrics
WORKDIR /metrics

# Environment variables
# These MUST be declared before the RUN below. package.json has a
# `postinstall: node node_modules/puppeteer/install.js` hook, so `npm ci` makes
# puppeteer fetch its own Chrome build; with the variables declared afterwards the
# hook ran unguarded and the layer hung with no output. The image already ships
# google-chrome-stable from apt, which is what PUPPETEER_BROWSER_PATH points at.
# PUPPETEER_SKIP_DOWNLOAD is the name puppeteer >= 19 reads; the older
# PUPPETEER_SKIP_CHROMIUM_DOWNLOAD is kept for compatibility.
ENV PUPPETEER_SKIP_DOWNLOAD=true
ENV PUPPETEER_SKIP_CHROMIUM_DOWNLOAD=true
ENV PUPPETEER_BROWSER_PATH=google-chrome-stable

# Setup
RUN chmod +x /metrics/source/app/action/index.mjs \
  # Install latest chrome dev package, fonts to support major charsets and skip chromium download on puppeteer install
  # Based on https://github.com/GoogleChrome/puppeteer/blob/master/docs/troubleshooting.md#running-puppeteer-in-docker
  && apt-get update \
  && apt-get install -y wget gnupg ca-certificates libgconf-2-4 \
  && wget -q -O - https://dl-ssl.google.com/linux/linux_signing_key.pub | apt-key add - \
  && sh -c 'echo "deb [arch=amd64] http://dl.google.com/linux/chrome/deb/ stable main" >> /etc/apt/sources.list.d/google.list' \
  && apt-get update \
  && apt-get install -y google-chrome-stable fonts-ipafont-gothic fonts-wqy-zenhei fonts-thai-tlwg fonts-kacst fonts-freefont-ttf libxss1 libx11-xcb1 libxtst6 lsb-release --no-install-recommends \
  # Install deno for miscellaneous scripts
  && apt-get install -y curl unzip \
  && curl -fsSL https://deno.land/x/install/install.sh | DENO_INSTALL=/usr/local sh \
  # Build toolchain for node-gyp native modules
  && apt-get install -y git g++ cmake pkg-config libssl-dev \
  # `gem install licensed` is deliberately dropped: it only backs the optional
  # `licenses` plugin (which degrades gracefully via imports.which("licensed")),
  # and nokogiri's native extension no longer builds against this base image,
  # which broke the whole docker build.
  # Install python for node-gyp
  && apt-get install -y python3 \
  # Clean apt/lists
  && rm -rf /var/lib/apt/lists/* \
  # Install node modules and rebuild indexes
  && npm ci --no-audit --no-fund \
  && npm run build

# Execute GitHub action
ENTRYPOINT node /metrics/source/app/action/index.mjs
