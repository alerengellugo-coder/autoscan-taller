#!/bin/sh
set -e

echo "Starting AutoScan deployment..."

# Wait for database if available
if [ -n "$DB_HOST" ]; then
    echo "Waiting for PostgreSQL at $DB_HOST:$DB_PORT..."
    until pg_isready -h "$DB_HOST" -p "${DB_PORT:-5432}" -U "${DB_USERNAME:-autoscan_admin}" -q; do
        echo "PostgreSQL not ready, waiting..."
        sleep 2
    done
    echo "PostgreSQL is ready!"
fi

# Run migrations
echo "Running database migrations..."
php artisan migrate --force --no-interaction

# Run seeders (only on first deploy or if no data exists)
if php artisan migrate:status 2>/dev/null | grep -q "No"; then
    echo "Running seeders..."
    php artisan db:seed --force --no-interaction
fi

# Clear caches
echo "Optimizing application..."
php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan event:cache

# Generate application key if not set
if [ -z "$APP_KEY" ] || [ "$APP_KEY" = "SomeRandomStringSomeRandomString" ]; then
    echo "Generating application key..."
    php artisan key:generate --force
fi

# Create storage link
php artisan storage:link --force 2>/dev/null || true

# Start supervisord (nginx + php-fpm)
echo "Starting services..."
exec /usr/bin/supervisord -c /etc/supervisor/conf.d/supervisord.conf
