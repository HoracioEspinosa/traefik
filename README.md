# Traefik Reverse Proxy

Configuración de Traefik para desarrollo local con soporte HTTPS usando certificados de mkcert.

## Requisitos

- Docker y Docker Compose
- mkcert (se instala automáticamente en macOS)

## Configuración inicial

1. **Configurar dominios:**

   Edita el archivo [.env](.env) y agrega tus dominios separados por comas:
   ```bash
   DOMAINS=cloudfrog.test,clarodrive.test,otrodominio.test
   ```

2. **Ejecutar script de inicialización:**
   ```bash
   ./init.sh
   ```

   Este script:
   - Instala mkcert si no está disponible (macOS)
   - Genera certificados SSL para cada dominio en `.env`
   - Crea el archivo de configuración dinámica
   - Crea la red Docker `web`

3. **Iniciar Traefik:**
   ```bash
   docker-compose up -d
   ```

## Configuración de servicios

Para que un servicio sea accesible a través de Traefik, agrega estas etiquetas:

### Servicio con HTTP backend (puerto 80)

```yaml
services:
  mi-app:
    image: mi-imagen
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.mi-app.rule=Host(`mi-app.test`)"
      - "traefik.http.routers.mi-app.entrypoints=websecure"
      - "traefik.http.routers.mi-app.tls=true"
      - "traefik.http.services.mi-app.loadbalancer.server.port=80"
    networks:
      - web
```

### Servicio con HTTPS backend (puerto 443)

```yaml
services:
  mi-app-segura:
    image: mi-imagen
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.mi-app.rule=Host(`mi-app.test`)"
      - "traefik.http.routers.mi-app.entrypoints=websecure"
      - "traefik.http.routers.mi-app.tls=true"
      - "traefik.http.services.mi-app.loadbalancer.server.scheme=https"
      - "traefik.http.services.mi-app.loadbalancer.server.port=443"
      - "traefik.http.services.mi-app.loadbalancer.serversTransport=skip-verify-transport"
    networks:
      - web
```

### Con subdominios

```yaml
labels:
  - "traefik.http.routers.mi-app.rule=Host(`mi-app.test`) || HostRegexp(`{subdomain:[a-z0-9-]+}.mi-app.test`)"
```

## Agregar nuevos dominios

1. Agrega el dominio a [.env](.env):
   ```bash
   DOMAINS=cloudfrog.test,clarodrive.test,nuevo.test
   ```

2. Ejecuta el script de inicialización:
   ```bash
   ./init.sh
   ```

Los cambios se aplicarán automáticamente sin necesidad de reiniciar Traefik.

## Dashboard

El dashboard de Traefik está disponible en: http://localhost:8090

## Configuración manual de servicios

Si un servicio no es detectado automáticamente por Traefik (puede ocurrir con ciertos contenedores), puedes configurarlo manualmente creando un archivo en `dynamic/`:

```yaml
# dynamic/miservicio.yml
http:
  routers:
    miservicio:
      rule: "Host(`miservicio.test`) || HostRegexp(`{subdomain:[a-z0-9-]+}.miservicio.test`)"
      entryPoints:
        - websecure
      service: miservicio
      tls: {}

  services:
    miservicio:
      loadBalancer:
        servers:
          - url: "https://nombre-contenedor:443"
        serversTransport: skip-verify-transport
```

Traefik detectará automáticamente el nuevo archivo sin necesidad de reiniciar.

## Resolución de hosts

Asegúrate de tener tus dominios `.test` configurados en `/etc/hosts`:

```
127.0.0.1 cloudfrog.test
127.0.0.1 clarodrive.test
127.0.0.1 mi-app.test
```

O usa un DNS local como dnsmasq para resolver automáticamente todos los `.test` a `127.0.0.1`.

## Estructura del proyecto

```
.
├── docker-compose.yml          # Configuración de Traefik
├── .env                        # Lista de dominios
├── init.sh                     # Script de inicialización
├── certs/                      # Certificados SSL (generados)
│   ├── cloudfrog-cert.pem
│   ├── cloudfrog-key.pem
│   ├── clarodrive-cert.pem
│   └── ...
└── dynamic/                    # Configuración dinámica de Traefik
    └── certificates.yml        # Configuración de certificados (generado)
```

## Notas de seguridad

- `skip-verify-transport` desactiva la verificación de certificados SSL en la comunicación backend
- Esto es seguro para desarrollo local, pero NO para producción
- Los certificados de mkcert solo son válidos en tu máquina local
