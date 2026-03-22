# syntax=docker/dockerfile:1.4
# Chrome library reference (list changes over time): https://pptr.dev/troubleshooting

ARG INSTALL_LOCAL_CHROME=true

# -----------------------------------------------------------------------------
# Composer: production vendor/
# -----------------------------------------------------------------------------
FROM composer:2 AS composer

WORKDIR /app

ENV COMPOSER_ALLOW_SUPERUSER=1

COPY composer.json composer.lock ./
RUN composer install \
    --no-dev \
    --no-scripts \
    --no-autoloader \
    --prefer-dist

COPY . .
RUN composer dump-autoload --optimize --classmap-authoritative --no-dev

# -----------------------------------------------------------------------------
# Frontend: Vite build -> public/build
# -----------------------------------------------------------------------------
FROM node:22-bookworm AS frontend

WORKDIR /app

ENV PUPPETEER_SKIP_DOWNLOAD=true

COPY package.json package-lock.json ./
RUN npm ci

COPY . .
RUN npm run build

# -----------------------------------------------------------------------------
# Runtime: PHP-FPM + Node (Puppeteer) + optional Chrome-for-Testing
# -----------------------------------------------------------------------------
FROM php:8.4-fpm-bookworm AS runtime

ARG INSTALL_LOCAL_CHROME=true

WORKDIR /var/www/html

ENV APP_ENV=production \
    NODE_ENV=production \
    TMPDIR=/tmp \
    TEMP=/tmp \
    TMP=/tmp \
    PUPPETEER_CACHE_DIR=/var/www/.cache/puppeteer \
    HOME=/var/www

# PHP extension build deps + Chrome shared libs + fonts (Bookworm)
# See: https://pptr.dev/troubleshooting#running-puppeteer-in-docker
RUN apt-get update && apt-get install -y --no-install-recommends \
    $PHPIZE_DEPS \
    ca-certificates \
    curl \
    git \
    gnupg \
    supervisor \
    unzip \
    libicu-dev \
    libzip-dev \
    default-libmysqlclient-dev \
    libpng-dev \
    libjpeg62-turbo-dev \
    libfreetype6-dev \
    fontconfig \
    fonts-liberation \
    fonts-noto-color-emoji \
    libasound2 \
    libatk-bridge2.0-0 \
    libatk1.0-0 \
    libcairo2 \
    libcups2 \
    libdbus-1-3 \
    libdrm2 \
    libexpat1 \
    libfontconfig1 \
    libgbm1 \
    libglib2.0-0 \
    libgtk-3-0 \
    libnspr4 \
    libnss3 \
    libpango-1.0-0 \
    libpangocairo-1.0-0 \
    libx11-6 \
    libx11-xcb1 \
    libxcb1 \
    libxcomposite1 \
    libxcursor1 \
    libxdamage1 \
    libxext6 \
    libxfixes3 \
    libxi6 \
    libxkbcommon0 \
    libxrandr2 \
    libxrender1 \
    libxss1 \
    libxtst6 \
    wget \
    xdg-utils \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j"$(nproc)" \
        bcmath \
        exif \
        gd \
        intl \
        opcache \
        pcntl \
        pdo_mysql \
        zip \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && docker-php-source delete \
    && apt-get purge -y --auto-remove $PHPIZE_DEPS \
    && rm -rf /var/lib/apt/lists/*

# Node.js 22 (LTS) + npm
RUN curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /var/www/.cache/puppeteer \
    && chown -R www-data:www-data /var/www

COPY --from=composer /app /var/www/html
COPY --from=frontend /app/public/build /var/www/html/public/build

ENV PUPPETEER_SKIP_DOWNLOAD=true

RUN npm ci --omit=dev \
    && if [ "$INSTALL_LOCAL_CHROME" = "true" ]; then \
        npx puppeteer browsers install chrome; \
    fi \
    && chown -R www-data:www-data /var/www/.cache /var/www/html/node_modules

RUN chown -R www-data:www-data \
        storage \
        bootstrap/cache

COPY docker/php/opcache.ini /usr/local/etc/php/conf.d/opcache.ini

COPY docker/php/docker-entrypoint-kodak.sh /usr/local/bin/docker-entrypoint-kodak.sh
RUN chmod +x /usr/local/bin/docker-entrypoint-kodak.sh

COPY docker/supervisor/supervisord.conf /etc/supervisor/supervisord.conf
COPY docker/supervisor/conf.d/ /etc/supervisor/conf.d/

EXPOSE 9000

ENTRYPOINT ["/usr/local/bin/docker-entrypoint-kodak.sh"]

# FPM is the default; worker service overrides CMD to `php artisan queue:work`.
CMD ["php-fpm", "-F"]

# -----------------------------------------------------------------------------
# Nginx: static assets from same app build (avoids empty bind mounts hiding public/)
# -----------------------------------------------------------------------------
FROM nginx:1.27-alpine AS nginx

COPY docker/nginx/default.conf /etc/nginx/conf.d/default.conf
COPY --from=runtime /var/www/html/public /var/www/html/public
