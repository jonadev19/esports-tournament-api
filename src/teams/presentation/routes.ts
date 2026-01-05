import { Router } from 'express';
import {
  createTeam,
  getAllTeams,
  getTeamById,
  addTeamMember,
  getTeamMembers,
  updateTeamMember,
  removeTeamMember
} from './TeamController.ts';

const router = Router();

// Rutas de Equipos
router.post('/', createTeam);              // Crear un nuevo equipo
router.get('/', getAllTeams);              // Obtener todos los equipos
router.get('/:id', getTeamById);           // Obtener un equipo específico

// Rutas de Roster (Miembros del Equipo)
router.post('/:teamId/members', addTeamMember);           // Añadir jugador al roster
router.get('/:teamId/members', getTeamMembers);           // Obtener miembros de un equipo
router.patch('/:teamId/members/:memberId', updateTeamMember); // Actualizar miembro
router.delete('/:teamId/members/:memberId', removeTeamMember); // Remover jugador del roster

export default router;
