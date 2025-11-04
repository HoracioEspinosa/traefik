#!/usr/bin/env bash

set -e

# Colores para output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}Inicializando Traefik en WSL...${NC}"

# Crear directorios necesarios
mkdir -p certs dynamic

# Verificar que mkcert esté instalado
if ! command -v mkcert &> /dev/null; then
    echo -e "${YELLOW}⚠️  mkcert no está instalado en WSL.${NC}"
    echo "Instalando mkcert..."

    # Descargar e instalar mkcert para Linux
    curl -JLO "https://dl.filippo.io/mkcert/latest?for=linux/amd64"
    chmod +x mkcert-v*-linux-amd64
    sudo mv mkcert-v*-linux-amd64 /usr/local/bin/mkcert

    # Instalar CA
    mkcert -install

    echo -e "${YELLOW}⚠️  IMPORTANTE: Los certificados también deben ser instalados en Windows.${NC}"
    echo -e "${YELLOW}    Ver README_WINDOWS.md para instrucciones.${NC}"
fi

# Cargar dominios desde .env
if [ -f .env ]; then
    source .env
else
    echo -e "${YELLOW}⚠️  Archivo .env no encontrado. Usando dominios por defecto.${NC}"
    DOMAINS="localhost"
fi

# Generar certificado genérico si no existe
if [ ! -f "certs/local-cert.pem" ]; then
    echo -e "${GREEN}📜 Generando certificado genérico...${NC}"
    mkcert -cert-file certs/local-cert.pem -key-file certs/local-key.pem "*.test" "localhost" "127.0.0.1"
else
    echo -e "${GREEN}✓ Certificado genérico ya existe${NC}"
fi

# Inicializar archivo de certificados dinámicos
cat > dynamic/certificates.yml <<EOF
tls:
  certificates:
EOF

# Procesar cada dominio
IFS=',' read -ra DOMAIN_ARRAY <<< "$DOMAINS"
for domain in "${DOMAIN_ARRAY[@]}"; do
    # Limpiar espacios
    domain=$(echo "$domain" | xargs)

    # Nombre del archivo sin el .test
    domain_name=$(echo "$domain" | sed 's/\.test$//')
    cert_file="certs/${domain_name}-cert.pem"
    key_file="certs/${domain_name}-key.pem"

    # Generar certificado si no existe
    if [ ! -f "$cert_file" ]; then
        echo -e "${GREEN}📜 Generando certificado para ${domain}...${NC}"
        mkcert -cert-file "$cert_file" -key-file "$key_file" "$domain" "*.${domain}"
    else
        echo -e "${GREEN}✓ Certificado para ${domain} ya existe${NC}"
    fi

    # Agregar al archivo de configuración dinámica
    cat >> dynamic/certificates.yml <<EOF
    - certFile: /etc/traefik/certs/${domain_name}-cert.pem
      keyFile: /etc/traefik/certs/${domain_name}-key.pem
EOF
done

# Agregar certificado genérico al final
cat >> dynamic/certificates.yml <<EOF
    - certFile: /etc/traefik/certs/local-cert.pem
      keyFile: /etc/traefik/certs/local-key.pem
EOF

echo -e "${GREEN}✅ Certificados generados exitosamente${NC}"
echo -e "${GREEN}📋 Configuración actualizada en dynamic/certificates.yml${NC}"

# Crear red de Docker si no existe
if ! docker network inspect web &> /dev/null; then
    echo -e "${GREEN}🔧 Creando red Docker 'web'...${NC}"
    docker network create web
else
    echo -e "${GREEN}✓ Red Docker 'web' ya existe${NC}"
fi

# Corregir permisos de archivos
chmod 600 certs/*.pem 2>/dev/null || true

echo -e "${GREEN}✅ Inicialización completa!${NC}"
echo -e "${YELLOW}Ejecuta 'docker-compose up -d' para iniciar Traefik${NC}"

# Mostrar información sobre certificados en Windows
echo ""
echo -e "${YELLOW}=== IMPORTANTE PARA WINDOWS ===${NC}"
echo -e "${YELLOW}Los certificados generados en WSL no son confiables automáticamente en Windows.${NC}"
echo -e "${YELLOW}Ver README_WINDOWS.md sección 'Instalar certificados en Windows'${NC}"
