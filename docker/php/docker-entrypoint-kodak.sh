#!/bin/sh
set -e

# Named volumes: SQLite + writable dirs for www-data (PHP-FPM)
mkdir -p /var/www/html/database /var/www/html/storage /var/www/html/bootstrap/cache
if [ ! -f /var/www/html/database/database.sqlite ]; then
    touch /var/www/html/database/database.sqlite
fi
chown -R www-data:www-data /var/www/html/database /var/www/html/storage /var/www/html/bootstrap/cache

# Queue worker + CLI need Chrome path; FPM does not run Browsershot (jobs run in worker).
if [ -z "${PUPPETEER_EXECUTABLE_PATH:-}" ] && [ -z "${BROWSER_WS_ENDPOINT:-}" ] && [ -z "${PUPPETEER_WS_ENDPOINT:-}" ]; then
    CHROME=$(find /var/www/.cache/puppeteer -path '*/chrome-linux64/chrome' -type f 2>/dev/null | head -n1)
    if [ -z "$CHROME" ]; then
        CHROME=$(find /var/www/.cache/puppeteer -name chrome -type f 2>/dev/null | head -n1)
    fi
    if [ -n "$CHROME" ]; then
        export PUPPETEER_EXECUTABLE_PATH="$CHROME"
    fi
fi

exec docker-php-entrypoint "$@"
