import type { Request, Response } from 'express';
import { pool } from '../../config/database.ts';
import {
  CreateTeamUseCase,
  GetAllTeamsUseCase,
  GetTeamByIdUseCase,
  AddTeamMemberUseCase,
  GetTeamMembersUseCase,
  UpdateTeamMemberUseCase,
  RemoveTeamMemberUseCase
} from '../application/index.ts';
import {
  PostgresTeamRepository,
  PostgresTeamMemberRepository,
  PostgresUserRepository
} from '../infrastructure/index.ts';
import {
  TeamAlreadyExistsError,
  TeamNotFoundError,
  UserNotFoundError,
  PlayerAlreadyInTeamError,
  TeamMemberNotFoundError,
  ValidationError
} from '../domain/index.ts';
import { CreateTeamSchema, AddTeamMemberSchema, UpdateTeamMemberSchema } from './dto/TeamDTO.ts';
import { ZodError } from 'zod';

// Repositories (injected dependencies)
const teamRepository = new PostgresTeamRepository(pool);
const teamMemberRepository = new PostgresTeamMemberRepository(pool);
const userRepository = new PostgresUserRepository(pool);

// Use Cases
const createTeamUseCase = new CreateTeamUseCase(teamRepository, userRepository);
const getAllTeamsUseCase = new GetAllTeamsUseCase(teamRepository);
const getTeamByIdUseCase = new GetTeamByIdUseCase(teamRepository, teamMemberRepository);
const addTeamMemberUseCase = new AddTeamMemberUseCase(teamRepository, teamMemberRepository, userRepository);
const getTeamMembersUseCase = new GetTeamMembersUseCase(teamRepository, teamMemberRepository);
const updateTeamMemberUseCase = new UpdateTeamMemberUseCase(teamMemberRepository);
const removeTeamMemberUseCase = new RemoveTeamMemberUseCase(teamMemberRepository);

/**
 * Error handler helper
 */
function handleError(error: unknown, res: Response): void {
  if (error instanceof ZodError) {
    res.status(400).json({
      error: 'Datos de entrada inválidos',
      details: error.issues.map(e => ({
        field: e.path.join('.'),
        message: e.message
      }))
    });
    return;
  }

  if (error instanceof ValidationError) {
    res.status(400).json({ error: error.message });
    return;
  }

  if (error instanceof TeamNotFoundError || error instanceof UserNotFoundError || error instanceof TeamMemberNotFoundError) {
    res.status(404).json({ error: error.message });
    return;
  }

  if (error instanceof TeamAlreadyExistsError) {
    res.status(409).json({ error: error.message });
    return;
  }

  if (error instanceof PlayerAlreadyInTeamError) {
    res.status(409).json({
      error: error.message,
      active_team: {
        name: error.teamName,
        tag: error.teamTag
      }
    });
    return;
  }

  console.error('Error inesperado:', error);
  res.status(500).json({ error: 'Error interno del servidor' });
}

/**
 * POST /api/teams - Crear un nuevo equipo
 */
export const createTeam = async (req: Request, res: Response): Promise<void> => {
  try {
    const dto = CreateTeamSchema.parse(req.body);

    const result = await createTeamUseCase.execute({
      name: dto.name,
      tag: dto.tag,
      logoUrl: dto.logo_url,
      ownerId: dto.owner_id
    });

    res.status(201).json({
      message: 'Equipo creado exitosamente',
      team: result.team
    });
  } catch (error) {
    handleError(error, res);
  }
};

/**
 * GET /api/teams - Obtener todos los equipos
 */
export const getAllTeams = async (_req: Request, res: Response): Promise<void> => {
  try {
    const result = await getAllTeamsUseCase.execute();

    res.json({
      teams: result.teams,
      total: result.total
    });
  } catch (error) {
    handleError(error, res);
  }
};

/**
 * GET /api/teams/:id - Obtener un equipo por ID
 */
export const getTeamById = async (req: Request, res: Response): Promise<void> => {
  try {
    const { id } = req.params;
    const result = await getTeamByIdUseCase.execute({ id });

    res.json({
      team: result.team,
      members: result.members
    });
  } catch (error) {
    handleError(error, res);
  }
};

/**
 * POST /api/teams/:teamId/members - Añadir jugador al roster
 */
export const addTeamMember = async (req: Request, res: Response): Promise<void> => {
  try {
    const { teamId } = req.params;
    const dto = AddTeamMemberSchema.parse(req.body);

    const result = await addTeamMemberUseCase.execute({
      teamId,
      userId: dto.user_id,
      gamePlayerId: dto.game_player_id,
      role: dto.role
    });

    res.status(201).json({
      message: `Jugador añadido al equipo ${result.teamName}`,
      member: result.member
    });
  } catch (error) {
    handleError(error, res);
  }
};

/**
 * GET /api/teams/:teamId/members - Obtener miembros de un equipo
 */
export const getTeamMembers = async (req: Request, res: Response): Promise<void> => {
  try {
    const { teamId } = req.params;
    const { active_only } = req.query;

    const result = await getTeamMembersUseCase.execute({
      teamId,
      activeOnly: active_only === 'true'
    });

    res.json({
      team: result.team,
      members: result.members,
      total: result.total
    });
  } catch (error) {
    handleError(error, res);
  }
};

/**
 * PATCH /api/teams/:teamId/members/:memberId - Actualizar miembro
 */
export const updateTeamMember = async (req: Request, res: Response): Promise<void> => {
  try {
    const { teamId, memberId } = req.params;
    const dto = UpdateTeamMemberSchema.parse(req.body);

    const result = await updateTeamMemberUseCase.execute({
      teamId,
      memberId: parseInt(memberId, 10),
      gamePlayerId: dto.game_player_id,
      role: dto.role,
      isActive: dto.is_active
    });

    res.json({
      message: 'Miembro actualizado exitosamente',
      member: result.member
    });
  } catch (error) {
    handleError(error, res);
  }
};

/**
 * DELETE /api/teams/:teamId/members/:memberId - Remover jugador
 */
export const removeTeamMember = async (req: Request, res: Response): Promise<void> => {
  try {
    const { teamId, memberId } = req.params;

    const result = await removeTeamMemberUseCase.execute({
      teamId,
      memberId: parseInt(memberId, 10)
    });

    res.json({
      message: `${result.username} ha sido removido del equipo`,
      member_id: result.memberId
    });
  } catch (error) {
    handleError(error, res);
  }
};
