-- ============================================
-- BATTLECORE: SCRIM & TOURNAMENT MANAGER
-- Database Schema for PostgreSQL
-- ============================================

-- Extensión para UUIDs (opcional, si prefieres UUIDs)
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================
-- 1. MÓDULO DE USUARIOS Y AUTENTICACIÓN
-- ============================================

CREATE TYPE user_role AS ENUM ('admin', 'organizer', 'captain', 'player');

CREATE TABLE users (
    id SERIAL PRIMARY KEY,  -- Uso interno (Joins rápidos)
    public_id UUID DEFAULT uuid_generate_v4() UNIQUE NOT NULL,  -- USO EXTERNO (API)
    email VARCHAR(255) UNIQUE NOT NULL,
    username VARCHAR(50) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,  -- Bcrypt/Argon2 hash
    role user_role DEFAULT 'player',
    is_active BOOLEAN DEFAULT TRUE,
    email_verified BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Índices para búsquedas frecuentes
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_username ON users(username);
CREATE INDEX idx_users_public_id ON users(public_id);

-- Tabla para tokens de refresh (opcional, para JWT refresh tokens)
CREATE TABLE refresh_tokens (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash VARCHAR(64) NOT NULL,  -- SHA-256 hash del token
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    ip_address INET,  -- Para auditoría
    user_agent TEXT,  -- Para auditoría
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_refresh_tokens_user ON refresh_tokens(user_id);
CREATE INDEX idx_refresh_tokens_expires ON refresh_tokens(expires_at);

-- ============================================
-- 2. MÓDULO DE EQUIPOS (TEAMS & ROSTERS)
-- ============================================

CREATE TABLE teams (
    id SERIAL PRIMARY KEY,  -- Uso interno
    public_id UUID DEFAULT uuid_generate_v4() UNIQUE NOT NULL,  -- USO EXTERNO (API)
    name VARCHAR(100) UNIQUE NOT NULL,
    tag VARCHAR(10) UNIQUE NOT NULL,  -- Ej: "FNC", "TSM", "G2"
    logo_url VARCHAR(500),
    owner_id INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_teams_owner ON teams(owner_id);
CREATE INDEX idx_teams_tag ON teams(tag);
CREATE INDEX idx_teams_public_id ON teams(public_id);

CREATE TYPE member_role AS ENUM ('captain', 'player', 'substitute', 'coach');

CREATE TABLE team_members (
    id SERIAL PRIMARY KEY,
    team_id INTEGER NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    game_player_id VARCHAR(100) NOT NULL,  -- ID dentro del juego (Free Fire, PUBG, etc.)
    role member_role DEFAULT 'player',
    is_active BOOLEAN DEFAULT TRUE,
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    left_at TIMESTAMP WITH TIME ZONE,
    
    -- Un jugador solo puede estar activo en UN equipo a la vez
    CONSTRAINT unique_active_player UNIQUE (user_id, is_active) 
        DEFERRABLE INITIALLY DEFERRED
);

CREATE INDEX idx_team_members_team ON team_members(team_id);
CREATE INDEX idx_team_members_user ON team_members(user_id);
CREATE INDEX idx_team_members_active ON team_members(is_active) WHERE is_active = TRUE;

-- Función para validar que un jugador no esté en múltiples equipos activos
CREATE OR REPLACE FUNCTION check_single_active_team()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.is_active = TRUE THEN
        IF EXISTS (
            SELECT 1 FROM team_members 
            WHERE user_id = NEW.user_id 
            AND is_active = TRUE 
            AND id != COALESCE(NEW.id, 0)
        ) THEN
            RAISE EXCEPTION 'El jugador ya está activo en otro equipo';
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_check_single_active_team
    BEFORE INSERT OR UPDATE ON team_members
    FOR EACH ROW
    EXECUTE FUNCTION check_single_active_team();

-- ============================================
-- 3. MÓDULO DE COMPETICIONES
-- ============================================

CREATE TYPE competition_type AS ENUM ('scrim', 'tournament', 'league');
CREATE TYPE competition_status AS ENUM ('draft', 'open', 'in_progress', 'completed', 'cancelled');

CREATE TABLE competitions (
    id SERIAL PRIMARY KEY,  -- Uso interno
    public_id UUID DEFAULT uuid_generate_v4() UNIQUE NOT NULL,  -- USO EXTERNO (API)
    name VARCHAR(200) NOT NULL,
    description TEXT,
    type competition_type NOT NULL,
    game VARCHAR(50) NOT NULL,  -- "Free Fire", "PUBG Mobile", etc.
    max_teams INTEGER NOT NULL CHECK (max_teams > 0),
    min_teams INTEGER DEFAULT 2 CHECK (min_teams >= 2),
    registration_start TIMESTAMP WITH TIME ZONE,
    registration_end TIMESTAMP WITH TIME ZONE,
    start_date TIMESTAMP WITH TIME ZONE NOT NULL,
    end_date TIMESTAMP WITH TIME ZONE,
    status competition_status DEFAULT 'draft',
    rules TEXT,
    prize_pool VARCHAR(500),
    created_by INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_competitions_status ON competitions(status);
CREATE INDEX idx_competitions_type ON competitions(type);
CREATE INDEX idx_competitions_dates ON competitions(start_date, end_date);
CREATE INDEX idx_competitions_public_id ON competitions(public_id);

-- Equipos registrados en competiciones
CREATE TYPE registration_status AS ENUM ('pending', 'confirmed', 'rejected', 'withdrawn');

CREATE TABLE competition_registrations (
    id SERIAL PRIMARY KEY,
    competition_id INTEGER NOT NULL REFERENCES competitions(id) ON DELETE CASCADE,
    team_id INTEGER NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    registered_by INTEGER NOT NULL REFERENCES users(id),
    status registration_status DEFAULT 'pending',
    registered_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    confirmed_at TIMESTAMP WITH TIME ZONE,
    
    CONSTRAINT unique_team_per_competition UNIQUE (competition_id, team_id)
);

CREATE INDEX idx_comp_reg_competition ON competition_registrations(competition_id);
CREATE INDEX idx_comp_reg_team ON competition_registrations(team_id);

-- ============================================
-- 4. MÓDULO DE SCRIMS (Manejo de Concurrencia)
-- ============================================

CREATE TYPE scrim_status AS ENUM ('scheduled', 'open', 'full', 'in_progress', 'completed', 'cancelled');

CREATE TABLE scrims (
    id SERIAL PRIMARY KEY,  -- Uso interno
    public_id UUID DEFAULT uuid_generate_v4() UNIQUE NOT NULL,  -- USO EXTERNO (API)
    competition_id INTEGER REFERENCES competitions(id) ON DELETE CASCADE,
    name VARCHAR(200) NOT NULL,
    scheduled_at TIMESTAMP WITH TIME ZONE NOT NULL,
    max_slots INTEGER NOT NULL CHECK (max_slots > 0 AND max_slots <= 100),
    available_slots INTEGER NOT NULL CHECK (available_slots >= 0),
    status scrim_status DEFAULT 'scheduled',
    room_id VARCHAR(50),  -- ID de la sala del juego
    room_password_hash VARCHAR(64),  -- SHA-256 hash de la contraseña
    created_by INTEGER NOT NULL REFERENCES users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT available_not_exceed_max CHECK (available_slots <= max_slots)
);

CREATE INDEX idx_scrims_status ON scrims(status);
CREATE INDEX idx_scrims_scheduled ON scrims(scheduled_at);
CREATE INDEX idx_scrims_available ON scrims(available_slots) WHERE available_slots > 0;
CREATE INDEX idx_scrims_public_id ON scrims(public_id);

CREATE TYPE scrim_registration_status AS ENUM ('confirmed', 'cancelled', 'no_show');

CREATE TABLE scrim_registrations (
    id SERIAL PRIMARY KEY,
    scrim_id INTEGER NOT NULL REFERENCES scrims(id) ON DELETE CASCADE,
    team_id INTEGER NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    slot_number INTEGER NOT NULL,
    registered_by INTEGER NOT NULL REFERENCES users(id),
    status scrim_registration_status DEFAULT 'confirmed',
    registered_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    -- Un equipo solo puede tener un slot por scrim
    CONSTRAINT unique_team_per_scrim UNIQUE (scrim_id, team_id),
    -- Cada slot es único por scrim
    CONSTRAINT unique_slot_per_scrim UNIQUE (scrim_id, slot_number)
);

CREATE INDEX idx_scrim_reg_scrim ON scrim_registrations(scrim_id);
CREATE INDEX idx_scrim_reg_team ON scrim_registrations(team_id);

-- ============================================
-- 5. MOTOR DE PUNTUACIÓN (SCORING ENGINE)
-- ============================================

-- Configuración de puntos por posición
CREATE TABLE scoring_configs (
    id SERIAL PRIMARY KEY,
    competition_id INTEGER NOT NULL REFERENCES competitions(id) ON DELETE CASCADE,
    position INTEGER NOT NULL CHECK (position > 0),
    points INTEGER NOT NULL DEFAULT 0,
    
    CONSTRAINT unique_position_per_competition UNIQUE (competition_id, position)
);

-- Puntos por kill (puede variar por competición)
CREATE TABLE kill_point_configs (
    id SERIAL PRIMARY KEY,
    competition_id INTEGER NOT NULL REFERENCES competitions(id) ON DELETE CASCADE,
    points_per_kill DECIMAL(5,2) NOT NULL DEFAULT 1.0,
    
    CONSTRAINT unique_kill_config_per_competition UNIQUE (competition_id)
);

-- Configuraciones adicionales de puntuación (bonificaciones)
CREATE TABLE bonus_configs (
    id SERIAL PRIMARY KEY,
    competition_id INTEGER NOT NULL REFERENCES competitions(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,  -- "MVP", "First Blood", etc.
    points INTEGER NOT NULL,
    description TEXT
);

-- ============================================
-- 6. PARTIDAS Y RESULTADOS
-- ============================================

CREATE TYPE match_status AS ENUM ('scheduled', 'in_progress', 'completed', 'cancelled');

CREATE TABLE matches (
    id SERIAL PRIMARY KEY,  -- Uso interno
    public_id UUID DEFAULT uuid_generate_v4() UNIQUE NOT NULL,  -- USO EXTERNO (API)
    competition_id INTEGER NOT NULL REFERENCES competitions(id) ON DELETE CASCADE,
    scrim_id INTEGER REFERENCES scrims(id) ON DELETE SET NULL,
    match_number INTEGER NOT NULL,
    name VARCHAR(200),
    scheduled_at TIMESTAMP WITH TIME ZONE,
    started_at TIMESTAMP WITH TIME ZONE,
    ended_at TIMESTAMP WITH TIME ZONE,
    status match_status DEFAULT 'scheduled',
    map_name VARCHAR(100),
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT unique_match_number UNIQUE (competition_id, match_number)
);

CREATE INDEX idx_matches_competition ON matches(competition_id);
CREATE INDEX idx_matches_scrim ON matches(scrim_id);
CREATE INDEX idx_matches_status ON matches(status);
CREATE INDEX idx_matches_public_id ON matches(public_id);

-- Resultados de cada equipo en cada partida
CREATE TABLE match_results (
    id SERIAL PRIMARY KEY,
    match_id INTEGER NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
    team_id INTEGER NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    position INTEGER NOT NULL CHECK (position > 0),
    kills INTEGER NOT NULL DEFAULT 0 CHECK (kills >= 0),
    position_points INTEGER NOT NULL DEFAULT 0,
    kill_points DECIMAL(10,2) NOT NULL DEFAULT 0,
    bonus_points INTEGER NOT NULL DEFAULT 0,
    total_points DECIMAL(10,2) NOT NULL DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT unique_team_per_match UNIQUE (match_id, team_id),
    CONSTRAINT unique_position_per_match UNIQUE (match_id, position)
);

CREATE INDEX idx_match_results_match ON match_results(match_id);
CREATE INDEX idx_match_results_team ON match_results(team_id);
CREATE INDEX idx_match_results_points ON match_results(total_points DESC);

-- Detalle de kills por jugador (opcional, para estadísticas detalladas)
CREATE TABLE player_match_stats (
    id SERIAL PRIMARY KEY,
    match_id INTEGER NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
    team_member_id INTEGER NOT NULL REFERENCES team_members(id) ON DELETE CASCADE,
    kills INTEGER NOT NULL DEFAULT 0,
    deaths INTEGER NOT NULL DEFAULT 0,
    assists INTEGER NOT NULL DEFAULT 0,
    damage_dealt INTEGER DEFAULT 0,
    survival_time INTEGER DEFAULT 0,  -- en segundos
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT unique_player_per_match UNIQUE (match_id, team_member_id)
);

-- ============================================
-- 7. LEADERBOARDS (TABLAS DE POSICIONES)
-- ============================================

CREATE TABLE leaderboards (
    id SERIAL PRIMARY KEY,
    competition_id INTEGER NOT NULL REFERENCES competitions(id) ON DELETE CASCADE,
    team_id INTEGER NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    total_points DECIMAL(10,2) NOT NULL DEFAULT 0,
    total_kills INTEGER NOT NULL DEFAULT 0,
    total_deaths INTEGER NOT NULL DEFAULT 0,
    matches_played INTEGER NOT NULL DEFAULT 0,
    wins INTEGER NOT NULL DEFAULT 0,  -- Veces en posición 1
    top_3_finishes INTEGER NOT NULL DEFAULT 0,
    top_5_finishes INTEGER NOT NULL DEFAULT 0,
    avg_position DECIMAL(5,2) DEFAULT 0,
    current_rank INTEGER,
    previous_rank INTEGER,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT unique_team_leaderboard UNIQUE (competition_id, team_id)
);

CREATE INDEX idx_leaderboards_competition ON leaderboards(competition_id);
CREATE INDEX idx_leaderboards_points ON leaderboards(competition_id, total_points DESC);
CREATE INDEX idx_leaderboards_rank ON leaderboards(competition_id, current_rank);

-- ============================================
-- 8. FUNCIONES Y TRIGGERS ÚTILES
-- ============================================

-- Función para actualizar el timestamp de updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar trigger a todas las tablas con updated_at
CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_teams_updated_at BEFORE UPDATE ON teams
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_competitions_updated_at BEFORE UPDATE ON competitions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_scrims_updated_at BEFORE UPDATE ON scrims
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_matches_updated_at BEFORE UPDATE ON matches
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_match_results_updated_at BEFORE UPDATE ON match_results
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Función para calcular puntos totales automáticamente
CREATE OR REPLACE FUNCTION calculate_match_points()
RETURNS TRIGGER AS $$
DECLARE
    v_position_points INTEGER;
    v_kill_multiplier DECIMAL(5,2);
BEGIN
    -- Obtener puntos por posición
    SELECT COALESCE(points, 0) INTO v_position_points
    FROM scoring_configs sc
    JOIN matches m ON m.competition_id = sc.competition_id
    WHERE m.id = NEW.match_id AND sc.position = NEW.position;
    
    -- Obtener multiplicador de kills
    SELECT COALESCE(points_per_kill, 1.0) INTO v_kill_multiplier
    FROM kill_point_configs kpc
    JOIN matches m ON m.competition_id = kpc.competition_id
    WHERE m.id = NEW.match_id;
    
    -- Calcular puntos
    NEW.position_points = COALESCE(v_position_points, 0);
    NEW.kill_points = NEW.kills * COALESCE(v_kill_multiplier, 1.0);
    NEW.total_points = NEW.position_points + NEW.kill_points + NEW.bonus_points;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_calculate_match_points
    BEFORE INSERT OR UPDATE ON match_results
    FOR EACH ROW
    EXECUTE FUNCTION calculate_match_points();

-- Función para actualizar el leaderboard después de cada resultado
CREATE OR REPLACE FUNCTION update_leaderboard()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO leaderboards (competition_id, team_id, total_points, total_kills, matches_played, wins, top_3_finishes, top_5_finishes)
    SELECT 
        m.competition_id,
        NEW.team_id,
        NEW.total_points,
        NEW.kills,
        1,
        CASE WHEN NEW.position = 1 THEN 1 ELSE 0 END,
        CASE WHEN NEW.position <= 3 THEN 1 ELSE 0 END,
        CASE WHEN NEW.position <= 5 THEN 1 ELSE 0 END
    FROM matches m WHERE m.id = NEW.match_id
    ON CONFLICT (competition_id, team_id) 
    DO UPDATE SET
        total_points = leaderboards.total_points + NEW.total_points - COALESCE(OLD.total_points, 0),
        total_kills = leaderboards.total_kills + NEW.kills - COALESCE(OLD.kills, 0),
        matches_played = leaderboards.matches_played + CASE WHEN OLD IS NULL THEN 1 ELSE 0 END,
        wins = leaderboards.wins + 
            CASE WHEN NEW.position = 1 THEN 1 ELSE 0 END - 
            CASE WHEN OLD IS NOT NULL AND OLD.position = 1 THEN 1 ELSE 0 END,
        top_3_finishes = leaderboards.top_3_finishes + 
            CASE WHEN NEW.position <= 3 THEN 1 ELSE 0 END - 
            CASE WHEN OLD IS NOT NULL AND OLD.position <= 3 THEN 1 ELSE 0 END,
        top_5_finishes = leaderboards.top_5_finishes + 
            CASE WHEN NEW.position <= 5 THEN 1 ELSE 0 END - 
            CASE WHEN OLD IS NOT NULL AND OLD.position <= 5 THEN 1 ELSE 0 END,
        updated_at = CURRENT_TIMESTAMP;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_leaderboard
    AFTER INSERT OR UPDATE ON match_results
    FOR EACH ROW
    EXECUTE FUNCTION update_leaderboard();

-- ============================================
-- 9. PROCEDIMIENTO PARA RESERVA SEGURA DE SLOTS
-- (Manejo de Race Conditions)
-- ============================================

CREATE OR REPLACE FUNCTION reserve_scrim_slot(
    p_scrim_id INTEGER,
    p_team_id INTEGER,
    p_user_id INTEGER
)
RETURNS TABLE (
    success BOOLEAN,
    message TEXT,
    slot_number INTEGER
) AS $$
DECLARE
    v_available INTEGER;
    v_slot INTEGER;
    v_scrim_status scrim_status;
BEGIN
    -- Bloqueo a nivel de fila para evitar race conditions
    SELECT s.available_slots, s.status INTO v_available, v_scrim_status
    FROM scrims s
    WHERE s.id = p_scrim_id
    FOR UPDATE;
    
    -- Validaciones
    IF v_scrim_status != 'open' THEN
        RETURN QUERY SELECT FALSE, 'El scrim no está abierto para registros'::TEXT, NULL::INTEGER;
        RETURN;
    END IF;
    
    IF v_available <= 0 THEN
        RETURN QUERY SELECT FALSE, 'No hay cupos disponibles'::TEXT, NULL::INTEGER;
        RETURN;
    END IF;
    
    -- Verificar si el equipo ya está registrado
    IF EXISTS (SELECT 1 FROM scrim_registrations WHERE scrim_id = p_scrim_id AND team_id = p_team_id) THEN
        RETURN QUERY SELECT FALSE, 'El equipo ya está registrado en este scrim'::TEXT, NULL::INTEGER;
        RETURN;
    END IF;
    
    -- Calcular número de slot
    v_slot := (SELECT max_slots FROM scrims WHERE id = p_scrim_id) - v_available + 1;
    
    -- Insertar registro
    INSERT INTO scrim_registrations (scrim_id, team_id, slot_number, registered_by)
    VALUES (p_scrim_id, p_team_id, v_slot, p_user_id);
    
    -- Actualizar slots disponibles
    UPDATE scrims 
    SET available_slots = available_slots - 1,
        status = CASE WHEN available_slots - 1 = 0 THEN 'full'::scrim_status ELSE status END
    WHERE id = p_scrim_id;
    
    RETURN QUERY SELECT TRUE, 'Registro exitoso'::TEXT, v_slot;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 10. VISTAS ÚTILES
-- ============================================

-- Vista de leaderboard con ranking
CREATE VIEW v_leaderboard_ranked AS
SELECT 
    l.*,
    t.name as team_name,
    t.tag as team_tag,
    c.name as competition_name,
    RANK() OVER (PARTITION BY l.competition_id ORDER BY l.total_points DESC, l.total_kills DESC) as calculated_rank
FROM leaderboards l
JOIN teams t ON t.id = l.team_id
JOIN competitions c ON c.id = l.competition_id;

-- Vista de scrims disponibles
CREATE VIEW v_available_scrims AS
SELECT 
    s.*,
    c.name as competition_name,
    u.username as created_by_username
FROM scrims s
LEFT JOIN competitions c ON c.id = s.competition_id
JOIN users u ON u.id = s.created_by
WHERE s.status = 'open' AND s.available_slots > 0
ORDER BY s.scheduled_at;

-- Vista de equipos con sus miembros activos
CREATE VIEW v_team_rosters AS
SELECT 
    t.id as team_id,
    t.name as team_name,
    t.tag as team_tag,
    u.id as member_user_id,
    u.username as member_username,
    tm.game_player_id,
    tm.role as member_role,
    tm.joined_at
FROM teams t
JOIN team_members tm ON tm.team_id = t.id AND tm.is_active = TRUE
JOIN users u ON u.id = tm.user_id
WHERE t.is_active = TRUE
ORDER BY t.name, tm.role;

-- ============================================
-- 11. SEGURIDAD Y CONSTRAINTS ADICIONALES
-- ============================================

-- NOTA: Row Level Security (RLS) deshabilitado
-- Al no usar Supabase Auth, la autorización se maneja en el backend.
-- Si en el futuro decides usar Supabase Auth, puedes habilitar RLS.

-- Las políticas de seguridad deben implementarse en tu backend:
-- - Validar que usuarios solo vean/editen sus propios datos
-- - Validar roles (admin, organizer) antes de permitir acciones
-- - Validar ownership de equipos, competiciones, etc.

-- Constraints adicionales de integridad (ya definidos en las tablas):
-- ✓ Foreign keys con ON DELETE CASCADE/RESTRICT
-- ✓ Unique constraints en campos críticos
-- ✓ Check constraints para validaciones
-- ✓ Triggers para reglas de negocio

-- ============================================
-- 12. AUDITORÍA Y SEGURIDAD
-- ============================================

-- Tabla de auditoría para cambios críticos
CREATE TABLE audit_logs (
    id SERIAL PRIMARY KEY,
    table_name VARCHAR(50) NOT NULL,
    record_id INTEGER,
    action VARCHAR(20) NOT NULL,  -- INSERT, UPDATE, DELETE
    user_id INTEGER REFERENCES users(id),
    old_data JSONB,
    new_data JSONB,
    ip_address INET,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_audit_logs_table ON audit_logs(table_name);
CREATE INDEX idx_audit_logs_user ON audit_logs(user_id);
CREATE INDEX idx_audit_logs_created ON audit_logs(created_at);

-- Función para auditar cambios en usuarios
CREATE OR REPLACE FUNCTION audit_user_changes()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        -- Solo auditar cambios importantes
        IF (OLD.email != NEW.email) OR 
           (OLD.role != NEW.role) OR 
           (OLD.is_active != NEW.is_active) THEN
            INSERT INTO audit_logs (table_name, record_id, action, user_id, old_data, new_data)
            VALUES (
                'users',
                NEW.id,
                TG_OP,
                NEW.id,
                jsonb_build_object(
                    'email', OLD.email,
                    'role', OLD.role,
                    'is_active', OLD.is_active
                ),
                jsonb_build_object(
                    'email', NEW.email,
                    'role', NEW.role,
                    'is_active', NEW.is_active
                )
            );
        END IF;
    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO audit_logs (table_name, record_id, action, user_id, old_data)
        VALUES (
            'users',
            OLD.id,
            TG_OP,
            OLD.id,
            to_jsonb(OLD)
        );
    END IF;
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_audit_users
    AFTER UPDATE OR DELETE ON users
    FOR EACH ROW
    EXECUTE FUNCTION audit_user_changes();

-- Función para auditar cambios en equipos
CREATE OR REPLACE FUNCTION audit_team_changes()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        INSERT INTO audit_logs (table_name, record_id, action, user_id, old_data, new_data)
        VALUES (
            'teams',
            COALESCE(NEW.id, OLD.id),
            TG_OP,
            COALESCE(NEW.owner_id, OLD.owner_id),
            to_jsonb(OLD),
            CASE WHEN TG_OP = 'UPDATE' THEN to_jsonb(NEW) ELSE NULL END
        );
    END IF;
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_audit_teams
    AFTER UPDATE OR DELETE ON teams
    FOR EACH ROW
    EXECUTE FUNCTION audit_team_changes();

-- Función para limpiar tokens expirados automáticamente
CREATE OR REPLACE FUNCTION cleanup_expired_tokens()
RETURNS INTEGER AS $$
DECLARE
    deleted_count INTEGER;
BEGIN
    DELETE FROM refresh_tokens WHERE expires_at < CURRENT_TIMESTAMP;
    GET DIAGNOSTICS deleted_count = ROW_COUNT;
    RETURN deleted_count;
END;
$$ LANGUAGE plpgsql;

-- Función para validar que el email sea verificado antes de acciones críticas
CREATE OR REPLACE FUNCTION require_verified_email()
RETURNS TRIGGER AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM users 
        WHERE id = NEW.registered_by 
        AND email_verified = TRUE
    ) THEN
        RAISE EXCEPTION 'Debes verificar tu email antes de realizar esta acción';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar validación de email verificado a registros críticos
CREATE TRIGGER trigger_require_verified_scrim_registration
    BEFORE INSERT ON scrim_registrations
    FOR EACH ROW
    EXECUTE FUNCTION require_verified_email();

CREATE TRIGGER trigger_require_verified_competition_registration
    BEFORE INSERT ON competition_registrations
    FOR EACH ROW
    EXECUTE FUNCTION require_verified_email();