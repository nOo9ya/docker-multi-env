#!/bin/sh
# Generate Diffie-Hellman parameters for enhanced SSL security
# This script should be run during container initialization

set -e

DHPARAM_FILE="/etc/nginx/ssl/dhparam.pem"
DHPARAM_SIZE=2048

# Check if dhparam file already exists
if [ ! -f "$DHPARAM_FILE" ]; then
    echo "Generating Diffie-Hellman parameters ($DHPARAM_SIZE bits)..."
    echo "This may take a few minutes..."
    
    # Create directory if it doesn't exist
    mkdir -p "$(dirname "$DHPARAM_FILE")"
    
    # Generate DH parameters
    openssl dhparam -out "$DHPARAM_FILE" $DHPARAM_SIZE
    
    # Set proper permissions
    chmod 644 "$DHPARAM_FILE"
    
    echo "DH parameters generated successfully at $DHPARAM_FILE"
else
    echo "DH parameters already exist at $DHPARAM_FILE"
fi