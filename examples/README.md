# Ejemplos de Configuración de Traefik

Esta carpeta contiene ejemplos de configuraciones manuales para Traefik.

## Uso

1. **Copia el ejemplo que necesites a `dynamic/`:**
   ```bash
   cp examples/example.yml dynamic/mi-servicio.yml
   ```

2. **Edita el archivo con tus valores:**
   - Cambia el nombre del router y servicio
   - Actualiza el dominio en la regla `rule`
   - Cambia la URL del backend al nombre de tu contenedor
   - Ajusta el puerto si es necesario

3. **Traefik detectará el cambio automáticamente** (no requiere reinicio)

## Ejemplos Disponibles

### [example.yml](example.yml)

Configuración completa para un servicio con:
- Backend HTTPS (puerto 443)
- Soporte para subdominios con regex
- Transport que ignora verificación SSL
- Comentarios detallados explicando cada sección

**Cuándo usar este ejemplo:**
- Tu servicio no es detectado automáticamente por Traefik
- El backend usa HTTPS con certificados autofirmados
- Necesitas soporte para subdominios dinámicos

## Notas

- Los archivos en `examples/` son solo plantillas y no afectan a Traefik
- Solo los archivos en `dynamic/` son cargados por Traefik
- Puedes crear múltiples archivos `.yml` en `dynamic/`, uno por servicio
