# Esports Tournament API

API backend para gestionar equipos, rosters y competiciones en torneos y scrims.

**Estado:** Desarrollo

---

**Características principales**

- Registro y gestión de `teams` (equipos)
- Gestión de `rosters` (miembros del equipo) con validaciones de negocio
- Regla: un jugador no puede estar activo en dos equipos simultáneamente (validación en aplicación y en BD)
- Arquitectura limpia (Domain / Application / Infrastructure / Presentation)
- Conexión a base de datos PostgreSQL (ej. Supabase)

---

**Estructura del proyecto (resumen)**

- `src/teams/` - Módulo de equipos con capas:
  - `domain/` - Entidades, interfaces y errores
  - `application/` - Casos de uso (use-cases)
  - `infrastructure/` - Implementación de repositorios (Postgres)
  - `presentation/` - Controladores, rutas y validaciones (Zod)
- `src/config/` - Conexión a la base de datos
- `db/schema.sql` - Esquema y triggers para la BD

---

**Requisitos**

- Node.js >= 18
- pnpm (recomendado) o npm/yarn
- PostgreSQL / Supabase (base de datos)

---

**Instalación**

1. Clona el repositorio:

```bash
git clone <repo-url>
cd esports-tournament-api
```

2. Instala dependencias:

```bash
pnpm install
```

3. Crea un archivo `.env` basado en `.env.example` y configura tu conexión a Supabase/Postgres:

```ini
PORT=3000
DATABASE_URL=postgresql://user:password@host:port/database
JWT_SECRET=your-secret-key-here
NODE_ENV=development
```

4. Aplica el esquema de base de datos (si usas Supabase puedes ejecutar `db/schema.sql` desde SQL editor):

- El archivo `db/schema.sql` incluye tablas, tipos y un trigger que asegura que un jugador no esté activo en más de un equipo.

---

**Ejecución en desarrollo**

```bash
pnpm dev
```

> Nota: El script `dev` está definido en `package.json` (usa `node --watch src/index.ts`). Según tu flujo puedes usar `ts-node`, `tsx` o compilar con `tsc` y ejecutar el resultado en `dist/`.

---

**Endpoints principales (resumen)**

- `GET /health` — Health check

Teams
- `POST /api/teams` — Crear equipo
- `GET /api/teams` — Listar equipos
- `GET /api/teams/:id` — Obtener equipo con miembros

Roster
- `POST /api/teams/:teamId/members` — Añadir jugador al roster
- `GET /api/teams/:teamId/members` — Listar miembros
- `PATCH /api/teams/:teamId/members/:memberId` — Actualizar miembro
- `DELETE /api/teams/:teamId/members/:memberId` — Remover (desactivar) miembro

---

**Validaciones y reglas de negocio**

- La entrada de datos se valida con `zod` en los DTOs
- La regla "un jugador no puede estar activo en dos equipos" se aplica en:
  - Validación en la capa de aplicación antes de insertar
  - Trigger en la base de datos (`db/schema.sql`) para garantizar consistencia

---

**Tests**

- No hay tests incluidos por defecto. Si deseas usar `vitest`, instalalo como dependencia dev y añade la configuración:

```bash
pnpm add -D vitest
```

---

**Contribuir**

- Fork, crea una rama con la feature/bugfix, abre un PR y describe los cambios.
- Mantén la separación por capas y añade pruebas siempre que sea posible.

---

**Licencia**

- A determinar (añade un `LICENSE` si aplica)

---

Si quieres, puedo:

- Añadir ejemplos de requests (curl / Postman collection)
- Preparar scripts `pnpm` para `dev` con `tsx`/`ts-node` y `build` + `start`
- Añadir un `Makefile` o `README` en inglés

Dime qué prefieres y lo añado.
