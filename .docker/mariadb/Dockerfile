# Optimized MariaDB Dockerfile with security enhancements
ARG MARIADB_VERSION=10.11
ARG BUILD_DATE
ARG VCS_REF

FROM mariadb:${MARIADB_VERSION} as base

# Labels for metadata
LABEL maintainer="DevOps Team" \
      description="Optimized MariaDB with security and performance enhancements" \
      version="1.0" \
      build-date=${BUILD_DATE} \
      vcs-ref=${VCS_REF}

# Install additional tools and security updates
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    tini \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    && rm -rf /tmp/* \
    && rm -rf /var/tmp/*

# Create necessary directories with proper permissions
RUN mkdir -p \
    /var/lib/mysql-files \
    /var/log/mysql \
    /etc/mysql/mariadb.conf.d \
    && chown -R mysql:mysql \
        /var/lib/mysql \
        /var/lib/mysql-files \
        /var/log/mysql \
        /run/mysqld \
    && chmod 755 \
        /var/lib/mysql \
        /var/lib/mysql-files \
        /var/log/mysql \
        /run/mysqld

# Copy custom configuration
COPY my.cnf /etc/mysql/mariadb.conf.d/99-custom.cnf

# Copy initialization scripts
COPY init/ /docker-entrypoint-initdb.d/

# Set proper permissions for config files
RUN chmod 644 /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && chmod -R 644 /docker-entrypoint-initdb.d/*.sql \
    && chmod +x /docker-entrypoint-initdb.d/*.sh 2>/dev/null || true

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD mysqladmin ping -h localhost -u root -p${MYSQL_ROOT_PASSWORD} --silent || exit 1

# Use tini as init system
ENTRYPOINT ["/usr/bin/tini", "--", "docker-entrypoint.sh"]

# Expose MariaDB port
EXPOSE 3306

# Start MariaDB
CMD ["mysqld"]

# Production stage - optimized for production use
FROM base as production

# Production specific optimizations
RUN echo "# Production MariaDB Configuration" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "innodb_buffer_pool_size = 1G" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "innodb_log_file_size = 256M" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "innodb_flush_log_at_trx_commit = 2" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "query_cache_type = 1" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "query_cache_size = 256M" >> /etc/mysql/mariadb.conf.d/99-custom.cnf

# Development stage - with additional debugging and development tools
FROM base as development

# Install development tools
RUN apt-get update && apt-get install -y --no-install-recommends \
    vim \
    less \
    htop \
    mycli \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Development specific configuration
RUN echo "# Development MariaDB Configuration" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "general_log = 1" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "general_log_file = /var/log/mysql/general.log" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "slow_query_log = 1" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "slow_query_log_file = /var/log/mysql/slow.log" >> /etc/mysql/mariadb.conf.d/99-custom.cnf \
    && echo "long_query_time = 2" >> /etc/mysql/mariadb.conf.d/99-custom.cnf

# Backup stage - for backup operations
FROM production as backup

# Install backup tools
RUN apt-get update && apt-get install -y --no-install-recommends \
    mariadb-backup \
    pigz \
    cron \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Copy backup scripts
COPY backup-scripts/ /usr/local/bin/
RUN chmod +x /usr/local/bin/*.sh

# Setup cron for automated backups
RUN echo "0 2 * * * /usr/local/bin/backup.sh" | crontab -

# Add backup entrypoint
COPY backup-entrypoint.sh /backup-entrypoint.sh
RUN chmod +x /backup-entrypoint.sh

# Override entrypoint for backup operations
ENTRYPOINT ["/usr/bin/tini", "--", "/backup-entrypoint.sh"]