# Traefik en Windows / WSL

Guía específica para configurar y usar Traefik en Windows con WSL (Windows Subsystem for Linux).

## Requisitos Previos

- Windows 10/11 con WSL2
- Docker Desktop para Windows con integración WSL2 habilitada
- Ubuntu (o cualquier distribución de Linux) instalada en WSL2

## Diferencias con macOS/Linux

### 1. Instalación de mkcert

En WSL, necesitas instalar mkcert manualmente:

```bash
# Descargar mkcert
curl -JLO "https://dl.filippo.io/mkcert/latest?for=linux/amd64"
chmod +x mkcert-v*-linux-amd64
sudo mv mkcert-v*-linux-amd64 /usr/local/bin/mkcert

# Instalar la CA local
mkcert -install
```

**Importante para navegadores Windows:**

Los certificados generados en WSL **NO** serán confiados automáticamente por los navegadores en Windows. Tienes dos opciones:

#### Opción A: Instalar mkcert también en Windows (Recomendado)

1. Descarga mkcert para Windows desde: https://github.com/FiloSottile/mkcert/releases
2. Ejecuta en PowerShell (como Administrador):
   ```powershell
   mkcert -install
   ```
3. Copia los certificados desde WSL a Windows:
   ```bash
   # En WSL, después de ejecutar ./init.sh
   cp -r certs /mnt/c/Users/TU_USUARIO/traefik-certs
   ```
4. En Windows PowerShell, importa los certificados:
   ```powershell
   # Obtener la ruta de la CA de mkcert
   mkcert -CAROOT

   # Los certificados están en: C:\Users\TU_USUARIO\AppData\Local\mkcert
   ```

#### Opción B: Confiar manualmente los certificados en Windows

1. Copia `certs/*.pem` a Windows
2. Doble clic en cada archivo `.pem` → Instalar certificado
3. Seleccionar "Equipo local" → Siguiente
4. Seleccionar "Colocar todos los certificados en el siguiente almacén"
5. Examinar → "Entidades de certificación raíz de confianza"
6. Finalizar

### 2. Modificar init.sh para WSL

El script `init.sh` necesita detectar WSL. Crea un archivo `init-wsl.sh`:

```bash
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

echo -e "${GREEN}✅ Inicialización completa!${NC}"
echo -e "${YELLOW}Ejecuta 'docker-compose up -d' para iniciar Traefik${NC}"

# Mostrar información sobre certificados en Windows
echo ""
echo -e "${YELLOW}=== IMPORTANTE PARA WINDOWS ===${NC}"
echo -e "${YELLOW}Los certificados generados en WSL no son confiables automáticamente en Windows.${NC}"
echo -e "${YELLOW}Ver README_WINDOWS.md sección 'Instalar certificados en Windows'${NC}"
```

Hacer el script ejecutable:
```bash
chmod +x init-wsl.sh
```

### 3. Resolución DNS en Windows

#### Opción A: Editar hosts en Windows (Simple)

Editar `C:\Windows\System32\drivers\etc\hosts` (como Administrador):

```
127.0.0.1 example.test
127.0.0.1 clarodrive.test
# Agregar todos tus dominios .test
```

#### Opción B: dnsmasq en WSL (Avanzado)

1. Instalar dnsmasq en WSL:
   ```bash
   sudo apt-get update
   sudo apt-get install dnsmasq
   ```

2. Configurar dnsmasq:
   ```bash
   sudo nano /etc/dnsmasq.conf
   ```

   Agregar:
   ```
   address=/.test/127.0.0.1
   listen-address=127.0.0.1
   ```

3. **Configurar DNS en Windows:**
   - Abrir "Configuración de red e Internet"
   - Cambiar opciones del adaptador
   - Clic derecho en tu adaptador → Propiedades
   - IPv4 → Propiedades
   - Usar los siguientes servidores DNS:
     - Preferido: IP de WSL (ver con `ip addr show eth0` en WSL)
     - Alternativo: 8.8.8.8

### 4. Rutas de archivos

En WSL, las rutas de Windows están montadas en `/mnt/`:

```bash
# Windows: C:\Users\Usuario\Projects\Traefik
# WSL:     /mnt/c/Users/Usuario/Projects/Traefik
```

**Importante:** Mantén todos los archivos del proyecto dentro de WSL (tu home de Linux) para mejor rendimiento:

```bash
# Recomendado
~/projects/traefik

# No recomendado (lento)
/mnt/c/Users/Usuario/Projects/Traefik
```

### 5. Docker Desktop para Windows

Asegúrate de que Docker Desktop esté configurado correctamente:

1. **Habilitar integración WSL2:**
   - Docker Desktop → Settings → Resources → WSL Integration
   - Activar integración con tu distribución de Linux

2. **Verificar que Docker funciona en WSL:**
   ```bash
   docker ps
   docker-compose --version
   ```

### 6. Permisos de archivos

En WSL, los archivos creados pueden tener permisos incorrectos:

```bash
# Después de ejecutar init-wsl.sh
chmod 600 certs/*.pem
chmod 755 *.sh
```

## Configuración Paso a Paso

1. **Clonar/copiar el proyecto en WSL:**
   ```bash
   cd ~
   git clone <tu-repo> traefik
   cd traefik
   ```

2. **Crear archivo .env:**
   ```bash
   cp .env.example .env
   nano .env
   ```

   Editar:
   ```
   DOMAINS=example.test,otrodominio.test
   ```

3. **Ejecutar inicialización:**
   ```bash
   ./init-wsl.sh
   ```

4. **Instalar certificados en Windows** (ver sección arriba)

5. **Configurar DNS en Windows** (editar hosts o configurar dnsmasq)

6. **Iniciar Traefik:**
   ```bash
   docker-compose up -d
   ```

7. **Verificar:**
   - Dashboard: http://localhost:8090
   - Servicio: https://example.test

## Troubleshooting Windows/WSL

### Error: "Cannot connect to the Docker daemon"

Docker Desktop no está corriendo o la integración WSL2 no está habilitada.

**Solución:**
1. Iniciar Docker Desktop en Windows
2. Settings → Resources → WSL Integration → Habilitar tu distro

### Los certificados no son confiables en el navegador

Los certificados de WSL no se importan automáticamente en Windows.

**Solución:**
Seguir la sección "Instalar mkcert también en Windows" arriba.

### "Permission denied" al ejecutar scripts

Los scripts no tienen permisos de ejecución.

**Solución:**
```bash
chmod +x init-wsl.sh
chmod +x init.sh
```

### Performance lenta

Los archivos están en `/mnt/c/` (sistema de archivos de Windows).

**Solución:**
Mover el proyecto a tu home de WSL:
```bash
cp -r /mnt/c/Users/Usuario/Projects/Traefik ~/traefik
cd ~/traefik
```

### DNS no resuelve dominios .test

El archivo hosts de Windows no está actualizado o dnsmasq no está configurado.

**Solución:**
```bash
# Verificar resolución DNS
nslookup example.test

# Si falla, editar hosts en Windows (como Admin):
# C:\Windows\System32\drivers\etc\hosts
```

### WSL no puede acceder a puertos de Docker

Firewall de Windows bloqueando conexiones.

**Solución:**
1. Windows Security → Firewall & network protection
2. Allow an app through firewall
3. Agregar Docker Desktop

### Error: "network web not found"

La red Docker no existe.

**Solución:**
```bash
docker network create web
```

## Diferencias en Comandos

| Tarea | macOS/Linux | Windows/WSL |
|-------|-------------|-------------|
| Ejecutar init | `./init.sh` | `./init-wsl.sh` |
| Editar hosts | `/etc/hosts` | `C:\Windows\System32\drivers\etc\hosts` |
| Instalar mkcert | `brew install mkcert` | Manual desde GitHub |
| Ruta del proyecto | `~/Projects/Traefik` | `~/traefik` (no `/mnt/c/...`) |
| Ver logs | `docker-compose logs` | `docker-compose logs` (igual) |

## Recomendaciones

1. **Usar WSL2, no WSL1** - Mejor rendimiento y compatibilidad
2. **Mantener archivos en WSL** - No usar `/mnt/c/`
3. **Instalar mkcert en ambos** - WSL y Windows
4. **Usar Windows Terminal** - Mejor experiencia que CMD
5. **Backup regular** - WSL puede perder datos en actualizaciones de Windows

## Recursos Adicionales

- [Docker Desktop WSL2 Backend](https://docs.docker.com/desktop/wsl/)
- [WSL2 Networking](https://docs.microsoft.com/en-us/windows/wsl/networking)
- [mkcert GitHub](https://github.com/FiloSottile/mkcert)
- [Traefik Documentation](https://doc.traefik.io/traefik/)

## Notas Importantes

- **Firewall:** Windows Firewall puede bloquear conexiones. Asegúrate de permitir Docker.
- **Antivirus:** Algunos antivirus pueden interferir con Docker. Agregar excepción si es necesario.
- **Actualizaciones:** Después de actualizar Windows, verificar que Docker Desktop y WSL sigan funcionando.
- **Certificados:** Renovar certificados periódicamente (mkcert crea certificados con 2+ años de validez).
