#!/bin/sh
set -eu

PORT="${PORT:-10000}"
sed -i "s/^Listen 80$/Listen ${PORT}/" /etc/apache2/ports.conf
sed -i "s/<VirtualHost \*:80>/<VirtualHost *:${PORT}>/" /etc/apache2/sites-available/000-default.conf

mkdir -p /var/www/html/uploads/documents
chown www-data:www-data /var/www/html/uploads/documents

rm -f bootstrap/cache/config.php

php artisan migrate --force --no-interaction

exec apache2-foreground