# Stage 1: Build PHP dependencies with Composer
FROM composer:2 AS composer
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --optimize-autoloader --no-interaction
COPY . .

# Stage 2: Build frontend assets with Node
FROM node:18 AS node
WORKDIR /app
COPY package*.json ./
RUN npm install && npm run build
COPY . .

# Stage 3: Laravel runtime (PHP-FPM + Nginx)
FROM php:8.2-fpm-alpine AS app

# Install system dependencies
RUN apk add --no-cache \
    nginx \
    curl \
    zip \
    unzip \
    git \
    bash \
    supervisor \
    libpng-dev \
    oniguruma-dev \
    libxml2-dev \
    sqlite \
    && docker-php-ext-install pdo pdo_mysql mbstring exif pcntl bcmath gd

# Configure PHP
COPY ./docker/php.ini /usr/local/etc/php/conf.d/custom.ini

# Copy Laravel + vendor + built frontend
WORKDIR /var/www
COPY --from=composer /app ./
COPY --from=node /app/public ./public

# Configure Nginx
COPY ./docker/nginx.conf /etc/nginx/nginx.conf

# Configure Supervisor to run php-fpm + nginx
COPY ./docker/supervisord.conf /etc/supervisord.conf

# Set permissions
RUN chown -R www-data:www-data /var/www && chmod -R 755 /var/www

EXPOSE 80
CMD ["/usr/bin/supervisord", "-c", "/etc/supervisord.conf"]
