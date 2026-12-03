# Migración Tauri

- Leer `ROADMAP.md`, `PARITY.md` y cambios locales antes de continuar. Conservar trabajo visual existente.
- Fuente de seguimiento: `migration/roadmap.json`. Editar estados/evidencia y regenerar con `npm run migration:update`.
- `npm run migration:status` muestra seguimiento; no ejecuta compilación, pruebas ni servicios.
- Al conectar una operación nueva, actualizar inventario en `scripts/migration.mjs` y adaptadores/contratos TypeScript y Rust.
- Diseño de referencia: aplicación original y capturas `../ayuda/img/linux`. No sustituir por tablas genéricas ni declarar paridad por tener botones.
- Windows nativo, sin WSL obligatorio. Linux/macOS reutilizan motores existentes durante transición.
- Separar código implementado de validación por SO/arquitectura. No marcar pruebas pendientes como aprobadas.
- Respetar autorización de pruebas de la conversación; una petición de implementar no autoriza nuevas pruebas por sí sola. Toda prueba debe recoger sus procesos y servicios propios al terminar.
- No ejecutar comandos shell arbitrarios recibidos de UI, no registrar credenciales ni trasladar datos sin petición.
